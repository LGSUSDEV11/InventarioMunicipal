-- Roles y permisos de la aplicación — PostgreSQL. Ejecutar DESPUÉS de 01_postgresql_usuarios.sql.
-- Es idempotente: se puede correr varias veces. Misma matriz que 04_sqlserver_roles_permisos.sql.

CREATE TABLE IF NOT EXISTS roles (
    id_rol      SERIAL PRIMARY KEY,
    nombre      VARCHAR(30) NOT NULL UNIQUE,
    descripcion VARCHAR(200)
);

CREATE TABLE IF NOT EXISTS permisos (
    id_permiso  SERIAL PRIMARY KEY,
    clave       VARCHAR(50) NOT NULL UNIQUE,   -- modulo.accion, p. ej. bienes.crear
    modulo      VARCHAR(30) NOT NULL,
    descripcion VARCHAR(200)
);

CREATE TABLE IF NOT EXISTS roles_permisos (
    id_rol     INT NOT NULL REFERENCES roles(id_rol)       ON DELETE CASCADE,
    id_permiso INT NOT NULL REFERENCES permisos(id_permiso) ON DELETE CASCADE,
    PRIMARY KEY (id_rol, id_permiso)
);

INSERT INTO roles (nombre, descripcion) VALUES
    ('Administrador', 'Acceso total, incluida la administración de usuarios y catálogos'),
    ('Tesoreria', 'Altas y movimientos de bienes, registros contables, conciliación físico-contable y reportes'),
    ('Inventarios', 'Altas, traslados y cambios de situación de bienes; consulta de catálogos'),
    ('Contraloria', 'Auditoría: solo lectura, ve conciliación y exporta reportes'),
    ('Consulta', 'Solo lectura de bienes y reportes')
ON CONFLICT (nombre) DO UPDATE SET descripcion = EXCLUDED.descripcion;

INSERT INTO permisos (clave, modulo, descripcion) VALUES
    ('inicio.ver', 'inicio', 'Ver el dashboard de inicio'),
    ('bienes.ver', 'bienes', 'Consultar bienes'),
    ('bienes.crear', 'bienes', 'Dar de alta bienes'),
    ('bienes.editar', 'bienes', 'Modificar bienes'),
    ('bienes.eliminar', 'bienes', 'Eliminar bienes'),
    ('movimientos.ver', 'movimientos', 'Consultar movimientos'),
    ('movimientos.registrar', 'movimientos', 'Registrar movimientos de bienes'),
    ('conciliacion.ver', 'conciliacion', 'Consultar conciliaciones'),
    ('conciliacion.ejecutar', 'conciliacion', 'Ejecutar la conciliación físico-contable'),
    ('contabilidad.ver', 'contabilidad', 'Consultar registros contables de los bienes'),
    ('contabilidad.registrar', 'contabilidad', 'Registrar y modificar registros contables'),
    ('reportes.ver', 'reportes', 'Ver reportes en pantalla'),
    ('reportes.exportar', 'reportes', 'Exportar reportes a PDF/Excel'),
    ('usuarios.ver', 'usuarios', 'Ver la lista de usuarios'),
    ('usuarios.crear', 'usuarios', 'Crear usuarios'),
    ('usuarios.editar', 'usuarios', 'Editar usuarios, roles y contraseñas'),
    ('usuarios.eliminar', 'usuarios', 'Eliminar usuarios'),
    ('configuracion.ver', 'configuracion', 'Ver catálogos (tipos, áreas, edificios, cargos)'),
    ('configuracion.editar', 'configuracion', 'Modificar catálogos')
ON CONFLICT (clave) DO UPDATE SET modulo = EXCLUDED.modulo, descripcion = EXCLUDED.descripcion;

-- Administrador: todos los permisos (incluidos los que se agreguen después al volver a correr el script)
INSERT INTO roles_permisos (id_rol, id_permiso)
SELECT r.id_rol, p.id_permiso FROM roles r CROSS JOIN permisos p
WHERE r.nombre = 'Administrador'
ON CONFLICT DO NOTHING;

-- Resto de roles
INSERT INTO roles_permisos (id_rol, id_permiso)
SELECT r.id_rol, p.id_permiso
FROM (VALUES
    ('Tesoreria', 'inicio.ver'),
    ('Tesoreria', 'bienes.ver'),
    ('Tesoreria', 'bienes.crear'),
    ('Tesoreria', 'bienes.editar'),
    ('Tesoreria', 'movimientos.ver'),
    ('Tesoreria', 'movimientos.registrar'),
    ('Tesoreria', 'conciliacion.ver'),
    ('Tesoreria', 'conciliacion.ejecutar'),
    ('Tesoreria', 'contabilidad.ver'),
    ('Tesoreria', 'contabilidad.registrar'),
    ('Tesoreria', 'reportes.ver'),
    ('Tesoreria', 'reportes.exportar'),
    ('Inventarios', 'inicio.ver'),
    ('Inventarios', 'bienes.ver'),
    ('Inventarios', 'bienes.crear'),
    ('Inventarios', 'bienes.editar'),
    ('Inventarios', 'movimientos.ver'),
    ('Inventarios', 'movimientos.registrar'),
    ('Inventarios', 'reportes.ver'),
    ('Inventarios', 'reportes.exportar'),
    ('Inventarios', 'configuracion.ver'),
    ('Contraloria', 'inicio.ver'),
    ('Contraloria', 'bienes.ver'),
    ('Contraloria', 'movimientos.ver'),
    ('Contraloria', 'conciliacion.ver'),
    ('Contraloria', 'contabilidad.ver'),
    ('Contraloria', 'reportes.ver'),
    ('Contraloria', 'reportes.exportar'),
    ('Consulta', 'inicio.ver'),
    ('Consulta', 'bienes.ver'),
    ('Consulta', 'reportes.ver')
) AS m(rol, clave)
JOIN roles r    ON r.nombre = m.rol
JOIN permisos p ON p.clave  = m.clave
ON CONFLICT DO NOTHING;

-- usuarios.rol solo puede tener un rol existente (falla si hay usuarios con roles fuera del catálogo)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_usuarios_rol') THEN
        ALTER TABLE usuarios ADD CONSTRAINT fk_usuarios_rol
            FOREIGN KEY (rol) REFERENCES roles(nombre) ON UPDATE CASCADE;
    END IF;
END $$;

-- Permisos efectivos de cada usuario ACTIVO: SELECT clave FROM v_permisos_usuario WHERE usuario = 'x'
CREATE OR REPLACE VIEW v_permisos_usuario AS
SELECT u.id_usuario, u.usuario, u.rol, p.clave
FROM usuarios u
JOIN roles r           ON r.nombre = u.rol
JOIN roles_permisos rp ON rp.id_rol = r.id_rol
JOIN permisos p        ON p.id_permiso = rp.id_permiso
WHERE u.estado = 'Activo';

-- Función de consulta de permisos: SELECT fn_tiene_permiso('jperez', 'bienes.crear');
CREATE OR REPLACE FUNCTION fn_tiene_permiso(p_usuario VARCHAR, p_clave VARCHAR)
RETURNS BOOLEAN AS $fn$
    SELECT EXISTS (SELECT 1 FROM v_permisos_usuario
                   WHERE LOWER(usuario) = LOWER(p_usuario) AND clave = p_clave);
$fn$ LANGUAGE sql STABLE;

-- Opcional (endurecimiento): la cuenta de la app solo debe LEER el catálogo de permisos.
-- GRANT SELECT ON roles, permisos, roles_permisos, v_permisos_usuario TO app_inventario;
-- GRANT EXECUTE ON FUNCTION fn_tiene_permiso(VARCHAR, VARCHAR) TO app_inventario;
