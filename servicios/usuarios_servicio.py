"""Registro, inicio de sesión y administración de usuarios con doble base de datos.

PostgreSQL es la fuente de verdad: toda operación se confirma primero ahí y después se
replica en SQL Server usando el nombre de usuario como llave.

Replicación
- Altas y cambios: se hace UPDATE por usuario y, si no existía, INSERT (idempotente). Si SQL Server
  no responde, se marca la sincronización como pendiente y se corrige con sincronizar_todo().
- Bajas: antes de borrar en PostgreSQL se anota la baja en la tabla bajas_pendientes. Se marca como
  replicada cuando ya se borró también en SQL Server; si estaba caído, se reintenta al abrir la
  app y en cada login. Si el usuario se vuelve a crear antes de replicar la baja, esta se descarta.

Permisos
- Las operaciones administrativas reciben una Sesion y exigen el permiso en dos pasos: contra los
  permisos cargados en el login y contra la base (fn_tiene_permiso), que refleja al instante un
  cambio de rol o una cuenta desactivada.
- El registro público (login) no recibe rol: siempre crea cuentas con ROL_REGISTRO.
"""
import json
import re
from dataclasses import dataclass, field

from repositorios.repo_usuarios import RepoUsuarios
from servicios import seguridad

# Cuentas creadas desde la pantalla de login (autoregistro).
# Usa "Inactivo" si prefieres que un administrador las apruebe antes de entrar.
ROL_REGISTRO = "Consulta"
ESTADO_REGISTRO = "Activo"

MIN_PASSWORD = 8
RE_USUARIO = re.compile(r"^[A-Za-z0-9._-]{3,30}$")
ROLES = ("Administrador", "Tesoreria", "Inventarios", "Contraloria", "Consulta")
ESTADOS = ("Activo", "Inactivo")

MSG_CREDENCIALES = "Usuario o contraseña incorrectos."
MSG_SIN_PERMISO = "Tu rol no tiene permiso para realizar esta acción."
MSG_PERMISO_REVOCADO = ("Tus permisos cambiaron o tu cuenta ya no está activa. "
                        "Cierra sesión y vuelve a entrar.")
AVISO_SYNC = ("Se guardó en PostgreSQL, pero SQL Server no pudo actualizarse. "
              "Se sincronizará automáticamente cuando vuelva a estar disponible.")


@dataclass
class Resultado:
    ok: bool
    mensaje: str = ""
    datos: dict = field(default_factory=dict)
    sync_ok: bool = True  # False = PostgreSQL guardó pero SQL Server quedó pendiente


class ServicioUsuarios:

    def __init__(self, cnn_pg, cnn_sql=None):
        self.cnn_pg = cnn_pg
        self.cnn_sql = cnn_sql
        self.sync_pendiente = False

    # ------------------------------------------------------------------ acceso a BD
    def _pg(self, sql, params=None):
        return json.loads(self.cnn_pg.ejecutar_consulta(sql, params))

    def _sql(self, sql, params=None):
        if self.cnn_sql is None:
            return {"estado": False, "tipo": "ConexionError", "error": "SQL Server no configurado"}
        return json.loads(self.cnn_sql.ejecutar_consulta(sql, params))

    @staticmethod
    def _error(resp, defecto="Error de base de datos."):
        return resp.get("error") or resp.get("mensaje") or defecto

    def _buscar_pg(self, usuario):
        resp = self._pg(RepoUsuarios.PG_POR_USUARIO, (usuario,))
        if not resp.get("estado"):
            return None, self._error(resp, "No se pudo consultar PostgreSQL.")
        regs = resp["registros"]
        return (regs[0] if regs else None), None

    # ------------------------------------------------------------------ permisos
    def _exigir(self, sesion, clave):
        """Lanza PermissionError si la sesión no tiene el permiso. Falla cerrado ante cualquier duda."""
        if sesion is None or not sesion.tiene(clave):
            raise PermissionError(MSG_SIN_PERMISO)
        resp = self._pg(RepoUsuarios.PG_TIENE_PERMISO, (sesion.usuario, clave))
        regs = resp.get("registros") or []
        if not resp.get("estado") or not regs or not regs[0].get("permitido"):
            raise PermissionError(MSG_PERMISO_REVOCADO)

    # ------------------------------------------------------------------ validaciones
    @staticmethod
    def validar_usuario(usuario):
        if not RE_USUARIO.match(usuario or ""):
            return "El usuario debe tener de 3 a 30 caracteres: letras, números, punto, guion o guion bajo."
        return None

    @staticmethod
    def validar_password(password):
        if len(password or "") < MIN_PASSWORD:
            return f"La contraseña debe tener al menos {MIN_PASSWORD} caracteres."
        return None

    # ------------------------------------------------------------------ sincronización
    def _upsert_sql(self, fila):
        r = self._sql(RepoUsuarios.SQL_ACTUALIZAR_POR_USUARIO,
                      (fila["password"], fila["rol"], fila["estado"], fila["usuario"]))
        if r.get("estado") and r.get("filas_afectadas", 0) == 0:
            r = self._sql(RepoUsuarios.SQL_INSERTAR,
                          (fila["usuario"], fila["password"], fila["rol"], fila["estado"]))
        return r

    def _sincronizar_usuario(self, usuario):
        """Copia a SQL Server el estado actual (en PostgreSQL) de un usuario."""
        fila, err = self._buscar_pg(usuario)
        if err:
            self.sync_pendiente = True
            return False
        r = self._upsert_sql(fila) if fila else self._sql(RepoUsuarios.SQL_ELIMINAR_POR_USUARIO, (usuario,))
        ok = bool(r.get("estado"))
        if not ok:
            self.sync_pendiente = True
        return ok

    def _registrar_baja(self, usuario):
        """Anota la baja ANTES de borrar. Devuelve el id de la baja, o None si no se pudo anotar
        (p. ej. si aún no se ejecutó sql/01_postgresql_usuarios.sql)."""
        if not self._pg(RepoUsuarios.PG_BAJA_REGISTRAR, (usuario,)).get("estado"):
            return None
        r = self._pg(RepoUsuarios.PG_BAJA_ULTIMA, (usuario,))
        regs = r.get("registros") or []
        return regs[0]["id"] if r.get("estado") and regs and regs[0].get("id") else None

    def _procesar_bajas(self):
        """Replica a SQL Server las bajas pendientes. True si no quedó ninguna pendiente."""
        r = self._pg(RepoUsuarios.PG_BAJAS_PENDIENTES)
        if not r.get("estado"):
            return True  # tabla inexistente: no hay cola que procesar
        todo_ok = True
        for baja in r["registros"]:
            existe, err = self._buscar_pg(baja["usuario"])
            if err:
                todo_ok = False
                continue
            if existe is None:
                if not self._sql(RepoUsuarios.SQL_ELIMINAR_POR_USUARIO, (baja["usuario"],)).get("estado"):
                    todo_ok = False
                    continue
            # Si el usuario existe otra vez en PostgreSQL (se volvió a crear), la baja queda sin
            # efecto y se cierra sin tocar la copia de SQL Server.
            self._pg(RepoUsuarios.PG_BAJA_MARCAR, (baja["id"],))
        return todo_ok

    def sincronizar_todo(self, eliminar_sobrantes=False):
        """Iguala SQL Server con PostgreSQL. Devuelve (cambios, errores).
        Procesa primero las bajas pendientes. Con eliminar_sobrantes=True también borra de SQL Server
        a quien no exista en PostgreSQL (úsalo solo si estás seguro de que no hay usuarios ajenos)."""
        errores = []
        pg = self._pg(RepoUsuarios.PG_TODOS_CON_PASS)
        if not pg.get("estado"):
            return 0, [self._error(pg)]
        sq = self._sql(RepoUsuarios.SQL_TODOS_CON_PASS)
        if not sq.get("estado"):
            self.sync_pendiente = True
            return 0, [self._error(sq, "SQL Server no disponible.")]

        bajas_ok = self._procesar_bajas()
        if not bajas_ok:
            errores.append("Hay bajas pendientes de replicar a SQL Server.")

        def clave(f):
            return (f["usuario"] or "").strip().lower()

        def firma(f):
            return tuple((str(f[k]) if f[k] is not None else "").strip()
                         for k in ("usuario", "password", "rol", "estado"))

        # Se vuelve a leer SQL Server porque las bajas pudieron quitar filas
        sq = self._sql(RepoUsuarios.SQL_TODOS_CON_PASS)
        en_sql = {clave(f): f for f in sq.get("registros", [])}
        en_pg = {clave(f) for f in pg["registros"]}
        cambios = 0
        for fila in pg["registros"]:
            actual = en_sql.get(clave(fila))
            if actual is not None and firma(actual) == firma(fila):
                continue
            r = self._upsert_sql(fila)
            if r.get("estado"):
                cambios += 1
            else:
                errores.append(f"{fila['usuario']}: {self._error(r)}")
        if eliminar_sobrantes:
            for k, fila in en_sql.items():
                if k not in en_pg:
                    r = self._sql(RepoUsuarios.SQL_ELIMINAR_POR_USUARIO, (fila["usuario"],))
                    if r.get("estado"):
                        cambios += 1
                    else:
                        errores.append(f"{fila['usuario']}: {self._error(r)}")
        self.sync_pendiente = bool(errores)
        return cambios, errores

    def _reintentar_pendientes(self):
        if not self._procesar_bajas():
            self.sync_pendiente = True
        if self.sync_pendiente:
            self.sincronizar_todo()

    # ------------------------------------------------------------------ alta de usuarios
    def _crear(self, usuario, password, confirmacion, rol, estado):
        usuario = (usuario or "").strip()
        err = self.validar_usuario(usuario) or self.validar_password(password)
        if err:
            return Resultado(False, err)
        if confirmacion is not None and password != confirmacion:
            return Resultado(False, "Las contraseñas no coinciden.")
        if rol not in ROLES or estado not in ESTADOS:
            return Resultado(False, "Rol o estado no válido.")

        existente, err = self._buscar_pg(usuario)
        if err:
            return Resultado(False, err)
        if existente:
            return Resultado(False, "Ya existe un usuario con ese nombre.")

        resp = self._pg(RepoUsuarios.PG_INSERTAR,
                        (usuario, seguridad.hashear_password(password), rol, estado))
        if not resp.get("estado"):
            if resp.get("tipo") == "IntegrityError":
                return Resultado(False, "Ya existe un usuario con ese nombre.")
            return Resultado(False, self._error(resp, "No se pudo crear el usuario."))

        sync_ok = self._sincronizar_usuario(usuario)
        if sync_ok:
            self._reintentar_pendientes()
        return Resultado(True, f"Usuario '{usuario}' creado correctamente.",
                         {"usuario": usuario, "rol": rol, "estado": estado}, sync_ok)

    def registrar_publico(self, usuario, password, confirmacion=None):
        """Autoregistro desde el login. No acepta rol ni estado: siempre ROL_REGISTRO / ESTADO_REGISTRO."""
        return self._crear(usuario, password, confirmacion, ROL_REGISTRO, ESTADO_REGISTRO)

    def crear_usuario_admin(self, sesion, usuario, password, rol, estado="Activo"):
        """Alta hecha por un administrador: exige usuarios.crear."""
        self._exigir(sesion, "usuarios.crear")
        return self._crear(usuario, password, None, rol, estado)

    # ------------------------------------------------------------------ inicio de sesión
    def autenticar(self, usuario, password):
        usuario = (usuario or "").strip()
        if not usuario or not password:
            return Resultado(False, "Escribe tu usuario y contraseña.")

        fila, err = self._buscar_pg(usuario)
        if err:
            return Resultado(False, err)
        if fila is None:
            seguridad.verificar_falso(password)
            return Resultado(False, MSG_CREDENCIALES)
        if not seguridad.verificar_password(password, fila["password"]):
            return Resultado(False, MSG_CREDENCIALES)
        if fila["estado"] != "Activo":
            return Resultado(False, "Tu cuenta está inactiva. Contacta al administrador.")

        # Cuentas viejas en texto plano: se convierten a hash en ambas bases.
        if seguridad.necesita_rehash(fila["password"]):
            r = self._pg(RepoUsuarios.PG_ACTUALIZAR_PASS,
                         (seguridad.hashear_password(password), fila["id_usuario"]))
            if r.get("estado"):
                self._sincronizar_usuario(fila["usuario"])
        self._reintentar_pendientes()

        # Los permisos los define la base de datos (sql/03_postgresql_roles_permisos.sql)
        resp = self._pg(RepoUsuarios.PG_PERMISOS, (fila["id_usuario"],))
        if not resp.get("estado"):
            return Resultado(False, "No se pudieron cargar los permisos. Verifica que se ejecutó "
                                    "sql/03_postgresql_roles_permisos.sql en PostgreSQL.")
        permisos = [r["clave"] for r in resp["registros"]]

        return Resultado(True, "Acceso concedido.",
                         {"id_usuario": fila["id_usuario"], "usuario": fila["usuario"],
                          "rol": fila["rol"], "permisos": permisos}, not self.sync_pendiente)

    # ------------------------------------------------------------------ administración
    def actualizar(self, sesion, id_usuario, usuario, rol, estado, password=None):
        self._exigir(sesion, "usuarios.editar")
        if rol not in ROLES or estado not in ESTADOS:
            return Resultado(False, "Rol o estado no válido.")
        if password:
            err = self.validar_password(password)
            if err:
                return Resultado(False, err)
            resp = self._pg(RepoUsuarios.PG_ACTUALIZAR_CON_PASS,
                            (seguridad.hashear_password(password), rol, estado, id_usuario))
        else:
            resp = self._pg(RepoUsuarios.PG_ACTUALIZAR_SIN_PASS, (rol, estado, id_usuario))
        if not resp.get("estado"):
            return Resultado(False, self._error(resp, "No se pudo actualizar."))
        sync_ok = self._sincronizar_usuario(usuario)
        return Resultado(True, "Usuario actualizado correctamente.", sync_ok=sync_ok)

    def eliminar(self, sesion, id_usuario, usuario):
        self._exigir(sesion, "usuarios.eliminar")
        # 1) anotar la baja antes de borrar: si algo se interrumpe, no se pierde
        baja_id = self._registrar_baja(usuario)
        resp = self._pg(RepoUsuarios.PG_ELIMINAR, (id_usuario,))
        if not resp.get("estado"):
            if baja_id:
                self._pg(RepoUsuarios.PG_BAJA_MARCAR, (baja_id,))  # el borrado falló: se cancela la baja
            return Resultado(False, self._error(resp, "No se pudo eliminar."))
        # 2) replicar la baja a SQL Server (si está caído queda pendiente)
        if baja_id:
            sync_ok = self._procesar_bajas()
        else:
            sync_ok = self._sincronizar_usuario(usuario)  # sin tabla de bajas: intento directo
        if not sync_ok:
            self.sync_pendiente = True
        return Resultado(True, "Usuario eliminado.", sync_ok=sync_ok)
