import json
from conexion import ConexionPostgresql # O ConexionSqlServer

cnn = ConexionPostgresql() 
cnn.crear_conexion()

sql = ""

resultado = cnn.ejecutar_consulta(sql)
print(resultado)

cnn.cerrar_conexion()