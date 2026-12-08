--- ==========================================================================================================================================
--      TEMA: PROCEDIMIENTOS ALMACENADOS Y TRANSACCIONES
--      SISTEMA: CONTROL DE BIENES MUNICIPALES - SAHUAYO         MOTOR: SQL SERVER
--- ==========================================================================================================================================
-- Requiere haber ejecutado antes 04_sqlserver_roles_permisos.sql (usa dbo.fn_tiene_permiso) y 07 (tabla movimientos).

USE InventarioMunicipal;
GO

--- 1. Procedimiento: registrar un movimiento de un bien
-- Todo dentro de BEGIN TRAN ... COMMIT; si algo falla, el CATCH hace ROLLBACK y relanza el error a la app.
CREATE OR ALTER PROCEDURE dbo.sp_registrar_movimiento
    @codigo         VARCHAR(50),      -- codigo_inventario del bien
    @usuario        VARCHAR(50),      -- usuario de la app que hace el movimiento
    @tipo           VARCHAR(30),      -- Alta, Baja, Mantenimiento, Cambio de responsable, Cambio de ubicación
    @fecha          DATE,
    @descripcion    NVARCHAR(255) = NULL,
    @id_responsable INT = NULL,
    @id_ubicacion   INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRAN;

        -- El permiso se consulta en la BD en cada ejecución: si se revoca, el movimiento se rechaza al instante
        IF dbo.fn_tiene_permiso(@usuario, 'movimientos.registrar') = 0
            THROW 50001, 'El usuario no tiene el permiso movimientos.registrar', 1;

        DECLARE @id_bien INT = (SELECT id_bien FROM dbo.bienes WHERE codigo_inventario = @codigo);
        IF @id_bien IS NULL
            THROW 50002, 'No existe el bien con ese código', 1;

        DECLARE @id_usuario INT = (SELECT id_usuario FROM dbo.usuarios WHERE usuario = @usuario AND estado = 'Activo');
        IF @id_usuario IS NULL
            THROW 50003, 'El usuario no existe o está inactivo', 1;

        -- Paso 1: historial
        INSERT INTO dbo.movimientos (id_bien, id_usuario, tipo_movimiento, fecha_movimiento, descripcion)
        VALUES (@id_bien, @id_usuario, @tipo, @fecha, @descripcion);

        -- Paso 2: efecto sobre el bien
        IF @tipo = 'Cambio de responsable' AND @id_responsable IS NOT NULL
            UPDATE dbo.bienes SET id_responsable = @id_responsable WHERE id_bien = @id_bien;
        ELSE IF @tipo = 'Cambio de ubicación' AND @id_ubicacion IS NOT NULL
            UPDATE dbo.bienes SET id_ubicacion = @id_ubicacion WHERE id_bien = @id_bien;
        ELSE IF @tipo = 'Baja'
            UPDATE dbo.bienes SET estado = 'Baja' WHERE id_bien = @id_bien;
        ELSE IF @tipo = 'Mantenimiento'
            UPDATE dbo.bienes SET estado = 'Inactivo' WHERE id_bien = @id_bien;

        COMMIT TRAN;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRAN;
        THROW;   -- vuelve a lanzar el error para que la app lo reciba
    END CATCH
END;
GO

--- 2. Procedimiento: resumen de bienes por estado (para la demo en SSMS)
CREATE OR ALTER PROCEDURE dbo.sp_resumen_bienes
AS
BEGIN
    SET NOCOUNT ON;
    SELECT estado, COUNT(*) AS total FROM dbo.bienes GROUP BY estado ORDER BY estado;
END;
GO

--- 3. Permisos: la cuenta con la que entra la app (y los roles que registran movimientos) pueden ejecutarlos
GRANT EXECUTE ON dbo.sp_registrar_movimiento TO rol_administrador, rol_tesoreria, rol_inventarios;
GRANT EXECUTE ON dbo.sp_resumen_bienes TO rol_administrador, rol_tesoreria, rol_inventarios, rol_contraloria, rol_consulta;
GO

--- 4. Pruebas (ejecutar una por una)
-- 4.1 Movimiento correcto
-- EXEC dbo.sp_registrar_movimiento 'PON-AQUI-UN-CODIGO', 'tesoreria', 'Mantenimiento', '2026-12-05', 'Prueba desde SSMS';
-- 4.2 Usuario sin permiso: debe fallar y no dejar nada
-- EXEC dbo.sp_registrar_movimiento 'PON-AQUI-UN-CODIGO', 'consulta', 'Baja', '2026-12-05', 'No debe guardarse';
-- 4.3 Resumen
-- EXEC dbo.sp_resumen_bienes;
-- 4.4 Prueba de ROLLBACK a mano
-- BEGIN TRAN;
--   UPDATE dbo.bienes SET estado = 'Baja';
--   EXEC dbo.sp_resumen_bienes;     -- se ve el cambio
-- ROLLBACK TRAN;
-- EXEC dbo.sp_resumen_bienes;       -- todo volvió a como estaba
GO
