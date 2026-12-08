"""Operaciones sobre bienes que se ejecutan en PostgreSQL y SQL Server.

- alta():       TRANSACCIÓN desde la app: inserta el bien y su movimiento 'Alta' en un solo COMMIT.
                Si cualquier paso falla se hace ROLLBACK y no queda nada a medias.
- movimiento(): llama al PROCEDIMIENTO ALMACENADO sp_registrar_movimiento (sql/09 y sql/10).
- Antes de cada operación se consulta fn_tiene_permiso en la BD, así un permiso revocado en la
  base se respeta al momento, sin esperar a que el usuario vuelva a iniciar sesión.
- Con DEMO_ROLLBACK=1 en el .env, alta() provoca un error a propósito después del INSERT del bien
  para mostrar en vivo que el ROLLBACK lo deshace.
"""
import json
import os
from dataclasses import dataclass

from repositorios.repo_bienes import RepoBienes


@dataclass
class ResultadoMotor:
    motor: str
    ok: bool
    mensaje: str = ""


class OperacionesBienes:

    def __init__(self, conexiones, usuario):
        # conexiones: [cnn_pg, cnn_sql]; las que no estén conectadas se omiten
        self.conexiones = [c for c in conexiones if c is not None]
        self.usuario = usuario

    # ------------------------------------------------------------------ permisos
    def _tiene_permiso(self, cnn, clave):
        p = cnn.PARAM
        if cnn.NOMBRE_MOTOR == "SQL Server":
            sql = f"SELECT dbo.fn_tiene_permiso({p}, {p}) AS ok"
        else:
            sql = f"SELECT fn_tiene_permiso({p}, {p}) AS ok"
        resp = json.loads(cnn.ejecutar_consulta(sql, (self.usuario, clave)))
        return bool(resp.get("estado")) and bool(resp["registros"][0]["ok"])

    # ------------------------------------------------------------------ alta (transacción)
    def alta(self, d):
        """d: codigo, nombre, descripcion, fecha, valor, estado, id_tipo, id_ubicacion, id_responsable."""
        resultados = []
        for cnn in self._activas():
            motor = cnn.NOMBRE_MOTOR
            try:
                if not self._tiene_permiso(cnn, "bienes.crear"):
                    resultados.append(ResultadoMotor(motor, False, "Sin permiso bienes.crear en la base de datos."))
                    continue
                p = cnn.PARAM
                insertar_bien = (RepoBienes.PG_INSERTAR.replace(" RETURNING id_bien", "")
                                 if motor == "PostgreSQL" else RepoBienes.SQL_INSERTAR)
                insertar_mov = (
                    "INSERT INTO movimientos (id_bien, id_usuario, tipo_movimiento, fecha_movimiento, descripcion) "
                    f"SELECT b.id_bien, (SELECT id_usuario FROM usuarios WHERE usuario = {p}), "
                    f"{p}, {p}, {p} FROM bienes b WHERE b.codigo_inventario = {p}"
                )
                pasos = [
                    (insertar_bien, (d["codigo"], d["nombre"], d["descripcion"] or None, d["fecha"], d["valor"],
                                     d["estado"], d["id_tipo"], d["id_ubicacion"], d["id_responsable"])),
                ]
                if os.environ.get("DEMO_ROLLBACK") == "1":
                    pasos.append(("SELECT 1/0", None))  # error a propósito: deshace el INSERT anterior
                pasos.append((insertar_mov, (self.usuario, "Alta", d["fecha"],
                                             "Registro inicial del bien", d["codigo"])))
                resp = json.loads(cnn.ejecutar_transaccion(pasos))
                resultados.append(ResultadoMotor(motor, bool(resp.get("estado")),
                                                 resp.get("error", "") if not resp.get("estado") else ""))
            except Exception as e:
                resultados.append(ResultadoMotor(motor, False, str(e)))
        return resultados

    # ------------------------------------------------------------------ movimiento (procedimiento)
    def movimiento(self, codigo, tipo, fecha, descripcion, id_responsable=None, id_ubicacion=None):
        resultados = []
        for cnn in self._activas():
            motor = cnn.NOMBRE_MOTOR
            p = cnn.PARAM
            args = (codigo, self.usuario, tipo, fecha, descripcion or None, id_responsable, id_ubicacion)
            if motor == "SQL Server":
                sql = f"EXEC dbo.sp_registrar_movimiento {p}, {p}, {p}, {p}, {p}, {p}, {p}"
            else:
                sql = f"CALL sp_registrar_movimiento({p}, {p}, {p}, {p}, {p}, {p}, {p})"
            resp = json.loads(cnn.ejecutar_consulta(sql, args))
            resultados.append(ResultadoMotor(motor, bool(resp.get("estado")),
                                             "" if resp.get("estado") else resp.get("error", "")))
        return resultados

    def _activas(self):
        # SQL Server es opcional: se usa solo si ya hay conexión abierta
        return [c for c in self.conexiones if getattr(c, "CNX", None) is not None]

    @staticmethod
    def resumen(resultados, accion):
        """Texto para mostrar al usuario: una línea por motor."""
        lineas = []
        for r in resultados:
            if r.ok:
                lineas.append(f"✔ {r.motor}: {accion} correctamente.")
            else:
                lineas.append(f"✘ {r.motor}: no se guardó (se hizo ROLLBACK). {r.mensaje.splitlines()[0] if r.mensaje else ''}")
        return "\n".join(lineas) if lineas else "No hay conexiones activas."
