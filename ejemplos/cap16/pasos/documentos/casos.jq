# casos.json desde los tres ficheros de casos que ya tiene el libro:
#   jq -n --slurpfile e correos/esperadas.json --slurpfile p preguntas.json \
#     --slurpfile h peticiones.json -f casos.jq > casos.json
def id($familia; $n): "\($familia)-\(if $n < 10 then "0" else "" end)\($n)";
{
  fichas: [$e[0] | to_entries | to_entries[]
    | {id: id("ficha"; .key + 1), correo: .value.key,
       esperada: (.value.value
         | {nombre, precio, iva, unidades, garantiaMeses: .garantia_meses})}],
  preguntas: [$p[0] | to_entries[]
    | {id: id("pregunta"; .key + 1)} + .value],
  herramientas: [$h[0] | to_entries[]
    | {id: id("herramienta"; .key + 1)} + .value]
}
