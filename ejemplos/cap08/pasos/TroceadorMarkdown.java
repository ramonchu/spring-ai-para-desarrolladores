package com.ejemplo.catalogo.asistente;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import org.springframework.ai.document.Document;
import org.springframework.ai.document.DocumentTransformer;

/**
 * Parte cada documento en Markdown por sus secciones «## »: un fragmento
 * por sección, con el título del documento y el de la sección delante
 * del texto, los metadatos del documento y la sección en seccion.
 */
public class TroceadorMarkdown implements DocumentTransformer {

    @Override
    public List<Document> apply(List<Document> documentos) {
        List<Document> fragmentos = new ArrayList<>();
        for (Document documento : documentos) {
            String titulo = "";
            String seccion = null;
            StringBuilder texto = new StringBuilder();
            for (String linea : documento.getText().lines().toList()) {
                if (linea.startsWith("# ")) {
                    titulo = linea;
                } else if (linea.startsWith("## ")) {
                    anadir(fragmentos, documento, titulo, seccion, texto);
                    seccion = linea.substring(3).strip();
                    texto.setLength(0);
                } else if (seccion != null) {
                    texto.append(linea).append('\n');
                }
            }
            anadir(fragmentos, documento, titulo, seccion, texto);
        }
        return fragmentos;
    }

    private static void anadir(List<Document> fragmentos, Document documento,
            String titulo, String seccion, StringBuilder texto) {
        if (seccion == null) {
            return;  // lo que precede a la primera sección: el título
        }
        Map<String, Object> metadatos = new HashMap<>(documento.getMetadata());
        metadatos.put("seccion", seccion);
        fragmentos.add(new Document(titulo + "\n\n## " + seccion + "\n\n"
            + texto.toString().strip(), metadatos));
    }
}
