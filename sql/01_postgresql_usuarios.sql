-- Ejecutar UNA VEZ en PostgreSQL (base InventarioMunicipal).
-- El hash PBKDF2 mide ~120 caracteres; la columna debe ser más ancha que una contraseña normal.
ALTER TABLE usuarios ALTER COLUMN password TYPE VARCHAR(255);

-- Evita duplicados sin importar mayúsculas/minúsculas (Juan = juan).
CREATE UNIQUE INDEX IF NOT EXISTS ux_usuarios_usuario_lower ON usuarios (LOWER(usuario));

-- 'estado' debe ser texto ('Activo' / 'Inactivo'). Si la columna fuera BOOLEAN (como aparece en el
-- diagrama original), se convierte conservando los valores; si ya es texto, no hace nada.
DO $$
BEGIN
    IF (SELECT data_type FROM information_schema.columns
        WHERE table_schema = current_schema() AND table_name = 'usuarios' AND column_name = 'estado') = 'boolean' THEN
        ALTER TABLE usuarios ALTER COLUMN estado DROP DEFAULT;
        ALTER TABLE usuarios ALTER COLUMN estado TYPE VARCHAR(10)
            USING CASE WHEN estado THEN 'Activo' ELSE 'Inactivo' END;
        ALTER TABLE usuarios ALTER COLUMN estado SET DEFAULT 'Activo';
    END IF;
END $$;

-- Bajas de usuarios pendientes de replicar a SQL Server. La app anota aquí cada baja antes de
-- borrar el usuario y la marca como replicada cuando ya se borró también en SQL Server
-- (si SQL Server estaba caído, se reintenta al abrir la app y en cada login). Sirve además de bitácora.
CREATE TABLE IF NOT EXISTS bajas_pendientes (
    id              SERIAL PRIMARY KEY,
    usuario         VARCHAR(50) NOT NULL,
    fecha_baja      TIMESTAMP   NOT NULL DEFAULT NOW(),
    replicado       BOOLEAN     NOT NULL DEFAULT FALSE,
    fecha_replicado TIMESTAMP
);
CREATE INDEX IF NOT EXISTS ix_bajas_pendientes_sin_replicar ON bajas_pendientes (id) WHERE replicado = FALSE;
