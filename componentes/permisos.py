"""Permisos del usuario en sesión.

La definición de roles y permisos vive en la base de datos (sql/03 y sql/04); aquí solo se
guarda lo que la vista v_permisos_usuario devolvió al iniciar sesión, para mostrar u ocultar
módulos y botones. Sin permisos cargados se niega todo.
"""

# Permiso mínimo para que un módulo del menú sea visible
PERMISO_MODULO = {
    "inicio": "inicio.ver",
    "consulta": "bienes.ver",
    "alta": "bienes.crear",
    "movimientos": "movimientos.ver",
    "conciliacion": "conciliacion.ver",
    "reportes": "reportes.ver",
    "usuarios": "usuarios.ver",
    "seguridad": "usuarios.ver",
    "configuracion": "configuracion.ver",
}


class Permisos:

    def __init__(self, claves=()):
        self._claves = frozenset(claves or ())

    def tiene(self, clave):
        return clave in self._claves

    def puede_ver_modulo(self, modulo):
        return self.tiene(PERMISO_MODULO.get(modulo, ""))

    def modulos_permitidos(self):
        return [m for m in PERMISO_MODULO if self.puede_ver_modulo(m)]

    def claves(self):
        return self._claves

    def __len__(self):
        return len(self._claves)
