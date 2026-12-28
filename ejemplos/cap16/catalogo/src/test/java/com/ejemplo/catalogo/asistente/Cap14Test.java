package com.ejemplo.catalogo.asistente;

import static com.ejemplo.catalogo.asistente.Cap12Test.pide;
import static org.assertj.core.api.Assertions.assertThat;

import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Function;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.metadata.ChatResponseMetadata;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.model.Generation;
import org.springframework.ai.chat.prompt.Prompt;
import org.springframework.ai.document.Document;
import org.springframework.ai.vectorstore.SearchRequest;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.ai.vectorstore.filter.Filter;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.simple.JdbcClient;

import com.ejemplo.catalogo.PostgresDePrueba;
import com.ejemplo.catalogo.ProductoRepository;
import com.ejemplo.catalogo.asistente.AltaEncadenada.Camino;
import com.ejemplo.catalogo.asistente.EnrutadorPeticiones.Categoria;

import jakarta.validation.Validator;

/**
 * Cada camino de los patrones del capítulo 14 con ModeloFalso, sin red:
 * comprueba el camino tomado y las llamadas al modelo, no el texto.
 */
@SpringBootTest
@Import(PostgresDePrueba.class)
class Cap14Test {

    static final String USUARIO = "lucia.ferrer";
    static final String RESPUESTA = "Respuesta fija de ModeloFalso.";
    static final String CORREO = "Os ofrezco la Webcam Full HD 1080p a 45 €.";

    static final String OFERTA = "{\"oferta\": true}";
    static final String NO_ES_OFERTA = "{\"oferta\": false}";
    static final String WEBCAM = """
        {"nombre": "Webcam Full HD 1080p", "precio": 45, "iva": "aparte",
         "unidades": 60, "garantiaMeses": 24}""";
    static final String TECLADO = """
        {"nombre": "Teclado mecánico", "precio": 89.9, "iva": "aparte",
         "unidades": 10, "garantiaMeses": 24}""";
    static final String ALTAVOZ = """
        {"nombre": "Altavoz Bluetooth", "precio": null, "iva": null,
         "unidades": 200, "garantiaMeses": null}""";
    static final String GRATIS = """
        {"nombre": "Soporte para móvil", "precio": 0, "iva": null,
         "unidades": 20, "garantiaMeses": null}""";
    static final String COMPLETA = "{\"completa\": true, \"fallos\": []}";
    static final String INCOMPLETA =
        "{\"completa\": false, \"fallos\": [\"Falta el precio.\"]}";

    @Autowired
    HerramientasCatalogo catalogo;
    @Autowired
    HerramientasAlta altas;
    @Autowired
    ProductoRepository productos;
    @Autowired
    Validator validator;
    @Autowired
    JdbcClient jdbc;

    @BeforeEach
    @AfterEach
    void sinAltas() {
        jdbc.sql("DELETE FROM alta_pendiente").update();
        jdbc.sql("DELETE FROM producto WHERE id > 5").update();
    }

    int filas() {
        return jdbc.sql("SELECT count(*) FROM alta_pendiente")
            .query(Integer.class).single();
    }

    /** El builder de cada servicio, con la cuenta, como en la aplicación. */
    static ChatClient.Builder builder(ChatModel modelo) {
        return ChatClient.builder(modelo).defaultAdvisors(new CuentaAdvisor());
    }

    /** Qué paso pide el prompt, por el texto de su plantilla. */
    static String paso(Prompt prompt) {
        String texto = prompt.getContents();
        if (texto.contains("En oferta, pon true")) {
            return "clasificar";
        } else if (texto.contains("Extraes la ficha")) {
            return "extraer";
        } else if (texto.contains("Repartes una petición")) {
            return "enrutar";
        } else if (texto.contains("Compruebas la ficha")) {
            return "comprobar";
        } else if (texto.contains("solo con los fragmentos")) {
            return "documentos";
        }
        return "otro";
    }

    /** Un modelo que responde según el paso, con las respuestas dadas. */
    static ModeloFalso modelo(Map<String, String> respuestas) {
        return new ModeloFalso(prompt -> respuestas.get(paso(prompt)));
    }

    AltaEncadenada encadenado(ChatModel modelo) {
        return new AltaEncadenada(builder(modelo),
            new FichasService(builder(modelo), validator), catalogo, altas);
    }

    /** Lo que se ejecuta y lo que cuesta, como en BandejaProveedores. */
    static <T> T conCuenta(Cuenta cuenta, ScopedValue.CallableOp<T,
            RuntimeException> tarea) {
        return ScopedValue.where(Cuenta.ACTUAL, cuenta).call(tarea);
    }

    @Test
    void elEncadenadoProponeElAltaConDosLlamadas() {
        var modelo = modelo(Map.of("clasificar", OFERTA, "extraer", WEBCAM));
        var cuenta = new Cuenta();

        var resultado = conCuenta(cuenta,
            () -> encadenado(modelo).procesar(CORREO, USUARIO));

        assertThat(resultado.camino()).isEqualTo(Camino.alta_pendiente);
        assertThat(resultado.alta().solicitante()).isEqualTo(USUARIO);
        assertThat(modelo.prompts()).extracting(Cap14Test::paso)
            .containsExactly("clasificar", "extraer");
        assertThat(cuenta.coste().llamadas()).isEqualTo(2);
        assertThat(filas()).isEqualTo(1);
        assertThat(productos.count()).isEqualTo(5);
    }

    @Test
    void loQueNoEsUnaOfertaSeQuedaEnElPrimerPaso() {
        var modelo = modelo(Map.of("clasificar", NO_ES_OFERTA));

        var resultado = encadenado(modelo).procesar(CORREO, USUARIO);

        assertThat(resultado.camino()).isEqualTo(Camino.no_es_oferta);
        assertThat(modelo.llamadas()).isEqualTo(1);
        assertThat(filas()).isZero();
    }

    @Test
    void loQueYaEstaEnElCatalogoNoSePropone() {
        var modelo = modelo(Map.of("clasificar", OFERTA, "extraer", TECLADO));

        var resultado = encadenado(modelo).procesar(CORREO, USUARIO);

        assertThat(resultado.camino()).isEqualTo(Camino.ya_existe);
        assertThat(resultado.existente().id()).isEqualTo(1L);
        assertThat(filas()).isZero();
    }

    @Test
    void sinPrecioNoHayAltaYConPrecioCeroNiSeBusca() {
        var sinPrecio = modelo(Map.of("clasificar", OFERTA, "extraer", ALTAVOZ));
        var gratis = modelo(Map.of("clasificar", OFERTA, "extraer", GRATIS));

        var altavoz = encadenado(sinPrecio).procesar(CORREO, USUARIO);
        var soporte = encadenado(gratis).procesar(CORREO, USUARIO);

        assertThat(altavoz.camino()).isEqualTo(Camino.sin_precio);
        assertThat(soporte.camino()).isEqualTo(Camino.ficha_no_valida);
        assertThat(soporte.motivo())
            .isEqualTo("precio: tiene que ser mayor que 0");
        assertThat(filas()).isZero();
    }

    /** Un almacén con un fragmento de la política de garantía, sin red. */
    static VectorStore almacenConLaGarantia() {
        var fragmento = new Document("Todos los productos tienen tres años"
            + " de garantía.", Map.of("fuente", "politicas/garantia.md",
                "seccion", "Cuánto dura"));
        return new VectorStore() {
            @Override
            public void add(List<Document> documentos) {
            }

            @Override
            public void delete(List<String> ids) {
            }

            @Override
            public void delete(Filter.Expression filtro) {
            }

            @Override
            public List<Document> similaritySearch(SearchRequest peticion) {
                return List.of(fragmento);
            }
        };
    }

    EnrutadorPeticiones enrutador(ModeloFalso modelo) {
        return new EnrutadorPeticiones(builder(modelo), encadenado(modelo),
            new PeticionesService(builder(modelo), catalogo, altas),
            new DocumentosService(builder(modelo), almacenConLaGarantia(), 4,
                0.8));
    }

    @Test
    void elEnrutadorDivideLaPeticionMixta() {
        var modelo = modelo(Map.of(
            "enrutar", """
                {"tareas": [
                 {"categoria": "alta", "texto": "Da de alta la webcam."},
                 {"categoria": "reclamacion", "texto": "¿Lo cubre la garantía?"}]}""",
            "extraer", WEBCAM,
            "documentos", """
                {"texto": "Sí: tres años.", "citas": [{"fuente":
                 "politicas/garantia.md", "seccion": "Cuánto dura"}]}"""));

        RespuestaEnrutada respuesta = enrutador(modelo).atender(
            "Da de alta la webcam. ¿Lo cubre la garantía?\n\n" + CORREO, USUARIO);

        assertThat(respuesta.partes()).extracting(RespuestaEnrutada.Parte::categoria)
            .containsExactly(Categoria.alta, Categoria.reclamacion);
        assertThat(respuesta.partes().get(0).resultado())
            .isInstanceOfSatisfying(AltaEncadenada.Resultado.class, r ->
                assertThat(r.camino()).isEqualTo(Camino.alta_pendiente));
        assertThat(respuesta.partes().get(1).resultado())
            .isInstanceOfSatisfying(Respuesta.class, r ->
                assertThat(r.citas()).extracting(Cita::fuente)
                    .containsExactly("politicas/garantia.md"));
        // El alta entra por el segundo paso: el enrutador ya ha clasificado.
        assertThat(modelo.prompts()).extracting(Cap14Test::paso)
            .containsExactly("enrutar", "extraer", "documentos");
        assertThat(respuesta.coste().llamadas()).isEqualTo(3);
        assertThat(filas()).isEqualTo(1);
    }

    @Test
    void laConsultaVaAlBucleDeHerramientas() {
        var modelo = new ModeloFalso(
            new AssistantMessage("""
                {"tareas": [{"categoria": "consulta",
                 "texto": "¿Cuánto cuesta el teclado?"}]}"""),
            pide("buscarPorNombre", "{\"texto\": \"teclado\"}"),
            new AssistantMessage(RESPUESTA));

        RespuestaEnrutada respuesta = enrutador(modelo)
            .atender("¿Cuánto cuesta el teclado?", USUARIO);

        assertThat(respuesta.partes()).singleElement().satisfies(p ->
            assertThat(p.resultado()).isInstanceOfSatisfying(
                RespuestaPeticion.class, r -> assertThat(r.llamadas())
                    .extracting(RespuestaPeticion.Llamada::herramienta)
                    .containsExactly("buscarPorNombre")));
        assertThat(respuesta.coste().llamadas()).isEqualTo(3);
    }

    @Test
    void loQueNoEsDeNingunCaminoNoLlamaANadaMas() {
        var modelo = modelo(Map.of("enrutar", """
            {"tareas": [{"categoria": "otra",
             "texto": "¿Qué tiempo hará mañana?"}]}"""));

        RespuestaEnrutada respuesta = enrutador(modelo)
            .atender("¿Qué tiempo hará mañana?", USUARIO);

        assertThat(respuesta.partes()).singleElement().satisfies(p ->
            assertThat(p.resultado()).isEqualTo(EnrutadorPeticiones.NO_ATENDIDA));
        assertThat(modelo.llamadas()).isEqualTo(1);
    }

    FichasComprobadas comprobadas(ModeloFalso modelo) {
        return new FichasComprobadas(new FichasService(builder(modelo),
            validator), builder(modelo), 3);
    }

    @Test
    void laFichaDadaPorBuenaALaPrimeraEsUnaRonda() {
        var modelo = modelo(Map.of("extraer", WEBCAM, "comprobar", COMPLETA));

        var resultado = comprobadas(modelo).extraer(CORREO);

        assertThat(resultado.completa()).isTrue();
        assertThat(resultado.rondas()).hasSize(1);
        assertThat(modelo.llamadas()).isEqualTo(2);
    }

    @Test
    void elTopeCortaAlEvaluadorQueNuncaDaPorBuenaLaFicha() {
        var modelo = modelo(Map.of("extraer", ALTAVOZ, "comprobar", INCOMPLETA));

        var resultado = comprobadas(modelo).extraer(CORREO);

        assertThat(resultado.completa()).isFalse();
        assertThat(resultado.rondas()).hasSize(3);
        assertThat(resultado.ficha()).isNotNull();
        assertThat(modelo.prompts()).extracting(Cap14Test::paso).containsExactly(
            "extraer", "comprobar", "extraer", "comprobar", "extraer", "comprobar");
        // La ronda siguiente lleva los fallos de la anterior.
        assertThat(modelo.prompts().get(2).getUserMessage().getText())
            .contains("- Falta el precio.");
    }

    @Test
    void laRespuestaVaciaDelEvaluadorSeRepiteSinOtraRonda() {
        var comprobaciones = new AtomicInteger();
        var modelo = new ModeloFalso(prompt -> switch (paso(prompt)) {
            case "extraer" -> WEBCAM;
            default -> comprobaciones.incrementAndGet() == 1 ? "" : COMPLETA;
        });

        var resultado = comprobadas(modelo).extraer(CORREO);

        assertThat(resultado.completa()).isTrue();
        assertThat(resultado.rondas()).hasSize(1);
        assertThat(modelo.prompts()).extracting(Cap14Test::paso)
            .containsExactly("extraer", "comprobar", "comprobar");
    }

    @Test
    void unaFichaNoValidaVuelveConLosFallosDeLaValidacion() {
        var rondas = new AtomicInteger();
        var modelo = new ModeloFalso(prompt -> switch (paso(prompt)) {
            case "extraer" -> rondas.incrementAndGet() == 1 ? GRATIS : ALTAVOZ;
            default -> COMPLETA;
        });

        var resultado = comprobadas(modelo).extraer(CORREO);

        assertThat(resultado.rondas().getFirst().ficha()).isNull();
        assertThat(resultado.rondas().getFirst().fallos())
            .containsExactly("precio: tiene que ser mayor que 0");
        assertThat(resultado.completa()).isTrue();
        assertThat(modelo.prompts()).extracting(Cap14Test::paso)
            .containsExactly("extraer", "extraer", "comprobar");
    }

    @Test
    void elSemaforoDevuelveElPermisoDespuesDeLaLlamada() {
        var modelo = new ModeloLento(prompt -> "Hola");
        var limite = new LimitePorMinuto(1, Duration.ofMillis(300));
        var conUno = ChatClient.builder(modelo).defaultAdvisors(limite).build();
        var sinLimite = ChatClient.builder(modelo).defaultAdvisors(
            new LimitePorMinuto(0)).build();

        long conSemaforo = milisegundos(() -> {
            for (int i = 0; i < 2; i++) {
                conUno.prompt().user("Hola").call().content();
            }
        });
        long sinSemaforo = milisegundos(() -> {
            for (int i = 0; i < 2; i++) {
                sinLimite.prompt().user("Hola").call().content();
            }
        });

        // La segunda espera los 300 ms desde que acabó la primera (200 ms):
        // 200 + 300 + 200. Si el permiso volviera al empezar, serían 500.
        assertThat(conSemaforo).isGreaterThanOrEqualTo(680);
        assertThat(limite.esperas()).isEqualTo(1);
        assertThat(sinSemaforo).isLessThan(680);
        assertThat(modelo.llamadas.get()).isEqualTo(4);
    }

    static long milisegundos(Runnable tarea) {
        long inicio = System.nanoTime();
        tarea.run();
        return (System.nanoTime() - inicio) / 1_000_000;
    }

    /**
     * Un modelo que se puede llamar desde varios hilos: tarda 200 ms en
     * responder y cuenta cuántas llamadas lleva a la vez.
     */
    static class ModeloLento implements ChatModel {
        final AtomicInteger enCurso = new AtomicInteger();
        final AtomicInteger maximo = new AtomicInteger();
        final AtomicInteger llamadas = new AtomicInteger();
        final Function<Prompt, String> respuestas;

        ModeloLento(Function<Prompt, String> respuestas) {
            this.respuestas = respuestas;
        }

        @Override
        public ChatResponse call(Prompt prompt) {
            llamadas.incrementAndGet();
            maximo.accumulateAndGet(enCurso.incrementAndGet(), Math::max);
            try {
                Thread.sleep(200);
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
            } finally {
                enCurso.decrementAndGet();
            }
            return new ChatResponse(List.of(new Generation(
                new AssistantMessage(respuestas.apply(prompt)))),
                ChatResponseMetadata.builder().model("modelo-lento").build());
        }
    }

    @Test
    void enParaleloCadaCorreoVaEnSuHiloConSuCuenta(@TempDir Path documentos)
            throws Exception {
        Path correos = Files.createDirectory(documentos.resolve("correos"));
        List<String> nombres = List.of("Webcam", "Hub", "Lámpara");
        for (String nombre : nombres) {
            Files.writeString(correos.resolve(nombre + ".txt"), nombre);
        }
        var modelo = new ModeloLento(prompt -> switch (paso(prompt)) {
            case "clasificar" -> OFERTA;
            default -> "{\"nombre\": \"" + nombres.stream()
                .filter(prompt.getContents()::contains).findFirst().orElseThrow()
                + " de prueba\", \"precio\": 10, \"iva\": \"aparte\","
                + " \"unidades\": 5, \"garantiaMeses\": 24}";
        });
        var bandeja = new BandejaProveedores(encadenado(modelo), null,
            documentos.toString(), USUARIO, new LimitePorMinuto(0));

        var tanda = bandeja.enParalelo(bandeja.elegir(List.of()));

        assertThat(tanda.hechos()).extracting(BandejaProveedores.Hecho::correo)
            .containsExactly("Hub.txt", "Lámpara.txt", "Webcam.txt");
        assertThat(tanda.hechos()).allSatisfy(h -> {
            assertThat(h.error()).isNull();
            assertThat(h.resultado().camino()).isEqualTo(Camino.alta_pendiente);
            assertThat(h.coste().llamadas()).isEqualTo(2);
        });
        assertThat(modelo.llamadas.get()).isEqualTo(6);
        assertThat(modelo.maximo.get()).isGreaterThan(1);
        assertThat(filas()).isEqualTo(3);
    }
}
