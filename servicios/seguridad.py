"""Hash y verificación de contraseñas (solo librería estándar, sin dependencias nuevas)."""
import hashlib
import hmac
import secrets

PREFIJO = "pbkdf2_sha256"
ITERACIONES = 600_000


def hashear_password(password: str) -> str:
    """Devuelve 'pbkdf2_sha256$iteraciones$salt$hash' (unos 120 caracteres)."""
    salt = secrets.token_hex(16)
    dk = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), bytes.fromhex(salt), ITERACIONES)
    return f"{PREFIJO}${ITERACIONES}${salt}${dk.hex()}"


def es_hash(almacenado) -> bool:
    return isinstance(almacenado, str) and almacenado.startswith(PREFIJO + "$")


def verificar_password(password: str, almacenado) -> bool:
    """Compara contra un hash PBKDF2. Si el valor guardado no es un hash (cuentas
    creadas antes de este cambio, en texto plano) lo compara directamente."""
    if not almacenado:
        return False
    if es_hash(almacenado):
        try:
            _, iteraciones, salt, esperado = almacenado.split("$")
            dk = hashlib.pbkdf2_hmac(
                "sha256", password.encode("utf-8"), bytes.fromhex(salt), int(iteraciones)
            )
        except ValueError:
            return False
        return hmac.compare_digest(dk.hex(), esperado)
    return hmac.compare_digest(password.encode("utf-8"), str(almacenado).encode("utf-8"))


def necesita_rehash(almacenado) -> bool:
    """True si está en texto plano o con menos iteraciones que las actuales."""
    if not es_hash(almacenado):
        return True
    try:
        return int(almacenado.split("$")[1]) < ITERACIONES
    except (ValueError, IndexError):
        return True


_HASH_FALSO = hashear_password("relleno")


def verificar_falso(password: str) -> None:
    """Gasta el mismo tiempo que una verificación real (usuario inexistente)."""
    verificar_password(password, _HASH_FALSO)
