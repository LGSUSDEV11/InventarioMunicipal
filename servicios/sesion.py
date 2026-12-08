from dataclasses import dataclass


@dataclass(frozen=True)
class Sesion:
    """Quién está usando la app y qué permisos se le cargaron al iniciar sesión.

    El servicio de usuarios la recibe en cada operación sensible y además revalida contra la
    base de datos (fn_tiene_permiso), así un cambio de rol o una cuenta desactivada surten
    efecto sin esperar al siguiente login.
    """
    usuario: str
    rol: str = ""
    permisos: frozenset = frozenset()

    def tiene(self, clave: str) -> bool:
        return clave in self.permisos
