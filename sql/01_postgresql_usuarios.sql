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
