--- ==========================================================================================================================================
--      TEMA: TABLAS FALTANTES Y PERMISOS EN SQL SERVER
--      SISTEMA: CONTROL DE BIENES MUNICIPALES - SAHUAYO         MOTOR: SQL SERVER
--      FECHA: 30 DE NOVIEMBRE DEL 2026
--      AUTOR: ______________________________
--- ==========================================================================================================================================

-- Crea en SQL Server las tablas responsables, conciliaciones y movimientos (existen en PostgreSQL),
-- les pone datos de ejemplo y les aplica los permisos de cada rol.
-- Ejecutar DESPUÉS de 06_sqlserver_seguridad.sql (ya creó los roles y usuarios).

USE InventarioMunicipal;
GO

--- 1. Crear las tablas (solo si no existen)
-- responsables: persona que resguarda los bienes
IF OBJECT_ID('dbo.responsables') IS NULL
CREATE TABLE dbo.responsables (
    id_responsable INT IDENTITY(1,1) PRIMARY KEY,
    nombre         NVARCHAR(120) NOT NULL,
    estado         VARCHAR(10)   NOT NULL DEFAULT 'Activo',
    id_cargo       INT NULL,
    id_area        INT NULL,
    id_usuario     INT NULL
);
GO
-- conciliaciones: revisiones realizadas sobre un bien
IF OBJECT_ID('dbo.conciliaciones') IS NULL
CREATE TABLE dbo.conciliaciones (
    id_conciliacion INT IDENTITY(1,1) PRIMARY KEY,
    id_bien         INT NOT NULL,
    id_usuario      INT NOT NULL,
    fecha_revision  DATE NOT NULL DEFAULT GETDATE(),
    resultado       VARCHAR(30)  NOT NULL,
    observaciones   NVARCHAR(255) NULL
);
GO
-- movimientos: historial de operaciones sobre los bienes
IF OBJECT_ID('dbo.movimientos') IS NULL
CREATE TABLE dbo.movimientos (
    id_movimiento    INT IDENTITY(1,1) PRIMARY KEY,
    id_bien          INT NOT NULL,
    id_usuario       INT NOT NULL,
    tipo_movimiento  VARCHAR(30) NOT NULL,
    fecha_movimiento DATETIME NOT NULL DEFAULT GETDATE(),
    descripcion      NVARCHAR(255) NULL
);
GO

--- 2. Relaciones entre tablas (cada una va en su lote: si una falla, las demás se crean igual)
ALTER TABLE dbo.responsables ADD CONSTRAINT fk_responsables_cargo FOREIGN KEY (id_cargo) REFERENCES dbo.cargos(id_cargo);
GO
ALTER TABLE dbo.responsables ADD CONSTRAINT fk_responsables_area FOREIGN KEY (id_area) REFERENCES dbo.areas(id_area);
GO
ALTER TABLE dbo.responsables ADD CONSTRAINT fk_responsables_usuario FOREIGN KEY (id_usuario) REFERENCES dbo.usuarios(id_usuario);
GO
ALTER TABLE dbo.conciliaciones ADD CONSTRAINT fk_conciliaciones_bien FOREIGN KEY (id_bien) REFERENCES dbo.bienes(id_bien);
GO
ALTER TABLE dbo.conciliaciones ADD CONSTRAINT fk_conciliaciones_usuario FOREIGN KEY (id_usuario) REFERENCES dbo.usuarios(id_usuario);
GO
ALTER TABLE dbo.movimientos ADD CONSTRAINT fk_movimientos_bien FOREIGN KEY (id_bien) REFERENCES dbo.bienes(id_bien);
GO
ALTER TABLE dbo.movimientos ADD CONSTRAINT fk_movimientos_usuario FOREIGN KEY (id_usuario) REFERENCES dbo.usuarios(id_usuario);
GO

--- 3. Datos de ejemplo (solo si la tabla está vacía)
-- responsables: usa el primer cargo y la primera área que existan
INSERT INTO dbo.responsables (nombre, estado, id_cargo, id_area)
SELECT v.nombre, 'Activo',
       (SELECT TOP 1 id_cargo FROM dbo.cargos ORDER BY id_cargo),
       (SELECT TOP 1 id_area FROM dbo.areas ORDER BY id_area)
FROM (VALUES (N'María Guadalupe Hernández Ruiz'), (N'José Luis Ramírez Torres'),
             (N'Ana Patricia Gómez Silva'), (N'Carlos Alberto Mendoza Cruz')) AS v(nombre)
WHERE NOT EXISTS (SELECT 1 FROM dbo.responsables);
GO
-- movimientos: un alta y un traslado para los primeros bienes, a nombre del primer usuario
INSERT INTO dbo.movimientos (id_bien, id_usuario, tipo_movimiento, fecha_movimiento, descripcion)
SELECT TOP 3 b.id_bien, (SELECT TOP 1 id_usuario FROM dbo.usuarios ORDER BY id_usuario),
       'Alta', GETDATE(), N'Alta inicial del bien en el inventario'
FROM dbo.bienes b
WHERE NOT EXISTS (SELECT 1 FROM dbo.movimientos) AND EXISTS (SELECT 1 FROM dbo.usuarios)
ORDER BY b.id_bien;
GO
INSERT INTO dbo.movimientos (id_bien, id_usuario, tipo_movimiento, fecha_movimiento, descripcion)
SELECT TOP 2 b.id_bien, (SELECT TOP 1 id_usuario FROM dbo.usuarios ORDER BY id_usuario),
       'Traslado', GETDATE(), N'Traslado del bien a otra ubicación'
FROM dbo.bienes b
WHERE NOT EXISTS (SELECT 1 FROM dbo.movimientos WHERE tipo_movimiento = 'Traslado') AND EXISTS (SELECT 1 FROM dbo.usuarios)
ORDER BY b.id_bien;
GO
-- conciliaciones: revisión de los primeros bienes
INSERT INTO dbo.conciliaciones (id_bien, id_usuario, fecha_revision, resultado, observaciones)
SELECT TOP 3 b.id_bien, (SELECT TOP 1 id_usuario FROM dbo.usuarios ORDER BY id_usuario),
       GETDATE(), 'Conciliado', N'Sin diferencias entre el inventario y la contabilidad'
FROM dbo.bienes b
WHERE NOT EXISTS (SELECT 1 FROM dbo.conciliaciones) AND EXISTS (SELECT 1 FROM dbo.usuarios)
ORDER BY b.id_bien;
GO

--- 4. Permisos de los roles sobre estas tablas (los mismos del script 06)

-- rol_tesoreria
-- movimientos consultar e insertar
GRANT SELECT, INSERT ON dbo.movimientos TO rol_tesoreria;
-- conciliaciones consultar, insertar y actualizar
GRANT SELECT, INSERT, UPDATE ON dbo.conciliaciones TO rol_tesoreria;
-- responsables consultar
GRANT SELECT ON dbo.responsables TO rol_tesoreria;
-- no puede eliminar movimientos, registros contables ni conciliaciones
DENY DELETE ON dbo.movimientos TO rol_tesoreria;
DENY DELETE ON dbo.conciliaciones TO rol_tesoreria;
-- no puede modificar el historial de movimientos
DENY UPDATE ON dbo.movimientos TO rol_tesoreria;
DENY INSERT, UPDATE, DELETE ON dbo.responsables TO rol_tesoreria;

-- rol_inventarios
-- movimientos consultar e insertar
GRANT SELECT, INSERT ON dbo.movimientos TO rol_inventarios;
-- responsables consultar
GRANT SELECT ON dbo.responsables TO rol_inventarios;
-- no puede modificar ni eliminar el historial de movimientos
DENY UPDATE, DELETE ON dbo.movimientos TO rol_inventarios;
DENY SELECT, INSERT, UPDATE, DELETE ON dbo.conciliaciones TO rol_inventarios;
DENY INSERT, UPDATE, DELETE ON dbo.responsables TO rol_inventarios;

-- rol_contraloria
-- movimientos consultar
GRANT SELECT ON dbo.movimientos TO rol_contraloria;
-- conciliaciones consultar
GRANT SELECT ON dbo.conciliaciones TO rol_contraloria;
-- responsables consultar
GRANT SELECT ON dbo.responsables TO rol_contraloria;
DENY INSERT, UPDATE, DELETE ON dbo.movimientos TO rol_contraloria;
DENY INSERT, UPDATE, DELETE ON dbo.conciliaciones TO rol_contraloria;
DENY INSERT, UPDATE, DELETE ON dbo.responsables TO rol_contraloria;

-- rol_consulta
-- responsables consultar
GRANT SELECT ON dbo.responsables TO rol_consulta;
DENY INSERT, UPDATE, DELETE ON dbo.responsables TO rol_consulta;
-- no ve movimientos, contabilidad, conciliaciones ni usuarios
DENY SELECT, INSERT, UPDATE, DELETE ON dbo.movimientos TO rol_consulta;
DENY SELECT, INSERT, UPDATE, DELETE ON dbo.conciliaciones TO rol_consulta;
GO

--- 5. Comprobar que se crearon (debe mostrar filas en las tres)
SELECT 'responsables' AS tabla, COUNT(*) AS filas FROM dbo.responsables
UNION ALL SELECT 'conciliaciones', COUNT(*) FROM dbo.conciliaciones
UNION ALL SELECT 'movimientos', COUNT(*) FROM dbo.movimientos;
GO
