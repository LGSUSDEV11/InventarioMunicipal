-- Roles y permisos de la aplicación — SQL Server. Ejecutar DESPUÉS de 02_sqlserver_usuarios.sql.
-- Es idempotente: se puede correr varias veces. Misma matriz que 03_postgresql_roles_permisos.sql.

IF OBJECT_ID('dbo.roles', 'U') IS NULL
    CREATE TABLE dbo.roles (
        id_rol      INT IDENTITY(1,1) PRIMARY KEY,
        nombre      VARCHAR(30)  NOT NULL UNIQUE,
        descripcion VARCHAR(200) NULL
    );
GO

IF OBJECT_ID('dbo.permisos', 'U') IS NULL
    CREATE TABLE dbo.permisos (
        id_permiso  INT IDENTITY(1,1) PRIMARY KEY,
        clave       VARCHAR(50) NOT NULL UNIQUE,   -- modulo.accion, p. ej. bienes.crear
        modulo      VARCHAR(30) NOT NULL,
        descripcion VARCHAR(200) NULL
    );
GO

IF OBJECT_ID('dbo.roles_permisos', 'U') IS NULL
    CREATE TABLE dbo.roles_permisos (
        id_rol     INT NOT NULL REFERENCES dbo.roles(id_rol)        ON DELETE CASCADE,
        id_permiso INT NOT NULL REFERENCES dbo.permisos(id_permiso) ON DELETE CASCADE,
        PRIMARY KEY (id_rol, id_permiso)
    );
GO

MERGE dbo.roles AS destino
USING (VALUES
    ('Administrador', 'Acceso total, incluida la administración de usuarios y catálogos'),
    ('Tesoreria', 'Altas y movimientos de bienes, registros contables, conciliación físico-contable y reportes'),
    ('Inventarios', 'Altas, traslados y cambios de situación de bienes; consulta de catálogos'),
    ('Contraloria', 'Auditoría: solo lectura, ve conciliación y exporta reportes'),
    ('Consulta', 'Solo lectura de bienes y reportes')
) AS origen (nombre, descripcion)
ON destino.nombre = origen.nombre
WHEN MATCHED THEN UPDATE SET descripcion = origen.descripcion
WHEN NOT MATCHED THEN INSERT (nombre, descripcion) VALUES (origen.nombre, origen.descripcion);
GO

MERGE dbo.permisos AS destino
USING (VALUES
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
) AS origen (clave, modulo, descripcion)
ON destino.clave = origen.clave
WHEN MATCHED THEN UPDATE SET modulo = origen.modulo, descripcion = origen.descripcion
WHEN NOT MATCHED THEN INSERT (clave, modulo, descripcion) VALUES (origen.clave, origen.modulo, origen.descripcion);
GO

-- Administrador: todos los permisos
INSERT INTO dbo.roles_permisos (id_rol, id_permiso)
SELECT r.id_rol, p.id_permiso FROM dbo.roles r CROSS JOIN dbo.permisos p
WHERE r.nombre = 'Administrador'
  AND NOT EXISTS (SELECT 1 FROM dbo.roles_permisos x WHERE x.id_rol = r.id_rol AND x.id_permiso = p.id_permiso);
GO

-- Resto de roles
INSERT INTO dbo.roles_permisos (id_rol, id_permiso)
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
) AS m (rol, clave)
JOIN dbo.roles r    ON r.nombre = m.rol
JOIN dbo.permisos p ON p.clave  = m.clave
WHERE NOT EXISTS (SELECT 1 FROM dbo.roles_permisos x WHERE x.id_rol = r.id_rol AND x.id_permiso = p.id_permiso);
GO

-- usuarios.rol solo puede tener un rol existente (falla si hay usuarios con roles fuera del catálogo)
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'fk_usuarios_rol')
    ALTER TABLE dbo.usuarios ADD CONSTRAINT fk_usuarios_rol
        FOREIGN KEY (rol) REFERENCES dbo.roles(nombre) ON UPDATE CASCADE;
GO

-- Permisos efectivos de cada usuario ACTIVO: SELECT clave FROM v_permisos_usuario WHERE usuario = 'x'
CREATE OR ALTER VIEW dbo.v_permisos_usuario AS
SELECT u.id_usuario, u.usuario, u.rol, p.clave
FROM dbo.usuarios u
JOIN dbo.roles r           ON r.nombre = u.rol
JOIN dbo.roles_permisos rp ON rp.id_rol = r.id_rol
JOIN dbo.permisos p        ON p.id_permiso = rp.id_permiso
WHERE u.estado = 'Activo';
GO

-- Función de consulta de permisos: SELECT dbo.fn_tiene_permiso('jperez', 'bienes.crear');
CREATE OR ALTER FUNCTION dbo.fn_tiene_permiso (@usuario VARCHAR(50), @clave VARCHAR(50))
RETURNS BIT
AS
BEGIN
    RETURN CASE WHEN EXISTS (SELECT 1 FROM dbo.v_permisos_usuario
                             WHERE usuario = @usuario AND clave = @clave) THEN 1 ELSE 0 END;
END;
GO
