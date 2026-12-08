--- ==========================================================================================================================================
--      TEMA: PROCEDIMIENTOS ALMACENADOS Y TRANSACCIONES
--      SISTEMA: CONTROL DE BIENES MUNICIPALES - SAHUAYO         MOTOR: POSTGRESQL
--- ==========================================================================================================================================
-- Requiere haber ejecutado antes 03_postgresql_roles_permisos.sql (usa fn_tiene_permiso).

--- 1. Procedimiento: registrar un movimiento de un bien
-- Hace todo en UNA transacción: valida el permiso en la BD, inserta el movimiento y actualiza el bien.
-- Si algo falla (RAISE EXCEPTION o error SQL), PostgreSQL deshace todo (ROLLBACK automático).
CREATE OR REPLACE PROCEDURE sp_registrar_movimiento(
    p_codigo         VARCHAR,          -- codigo_inventario del bien
    p_usuario        VARCHAR,          -- usuario de la app que hace el movimiento
    p_tipo           VARCHAR,          -- Alta, Baja, Mantenimiento, Cambio de responsable, Cambio de ubicación
    p_fecha          DATE,
    p_descripcion    VARCHAR DEFAULT NULL,
    p_id_responsable INT     DEFAULT NULL,
    p_id_ubicacion   INT     DEFAULT NULL)
LANGUAGE plpgsql
AS $$
DECLARE
    v_id_bien    INT;
    v_id_usuario INT;
BEGIN
    -- El permiso se consulta en la BD en cada ejecución: si se revoca, el movimiento se rechaza al instante
    IF NOT fn_tiene_permiso(p_usuario, 'movimientos.registrar') THEN
        RAISE EXCEPTION 'El usuario % no tiene el permiso movimientos.registrar', p_usuario;
    END IF;

    SELECT id_bien INTO v_id_bien FROM bienes WHERE codigo_inventario = p_codigo;
    IF v_id_bien IS NULL THEN
        RAISE EXCEPTION 'No existe el bien con código %', p_codigo;
    END IF;

    SELECT id_usuario INTO v_id_usuario FROM usuarios WHERE usuario = p_usuario AND estado = 'Activo';
    IF v_id_usuario IS NULL THEN
        RAISE EXCEPTION 'El usuario % no existe o está inactivo', p_usuario;
    END IF;

    -- Paso 1: historial
    INSERT INTO movimientos (id_bien, id_usuario, tipo_movimiento, fecha_movimiento, descripcion)
    VALUES (v_id_bien, v_id_usuario, p_tipo, p_fecha, p_descripcion);

    -- Paso 2: efecto sobre el bien
    IF p_tipo = 'Cambio de responsable' AND p_id_responsable IS NOT NULL THEN
        UPDATE bienes SET id_responsable = p_id_responsable WHERE id_bien = v_id_bien;
    ELSIF p_tipo = 'Cambio de ubicación' AND p_id_ubicacion IS NOT NULL THEN
        UPDATE bienes SET id_ubicacion = p_id_ubicacion WHERE id_bien = v_id_bien;
    ELSIF p_tipo = 'Baja' THEN
        UPDATE bienes SET estado = 'Baja' WHERE id_bien = v_id_bien;
    ELSIF p_tipo = 'Mantenimiento' THEN
        UPDATE bienes SET estado = 'Inactivo' WHERE id_bien = v_id_bien;
    END IF;
END;
$$;

--- 2. Procedimiento: otorgar o quitar un permiso a un rol (lo usa la pantalla "Roles y permisos" de la app)
-- Una sola transacción: valida que quien lo pide tenga usuarios.editar y modifica roles_permisos.
CREATE OR REPLACE PROCEDURE sp_asignar_permiso(
    p_admin   VARCHAR,     -- usuario de la app que hace el cambio
    p_rol     VARCHAR,     -- nombre del rol (Tesoreria, Consulta, ...)
    p_clave   VARCHAR,     -- clave del permiso (bienes.crear, ...)
    p_otorgar BOOLEAN)     -- TRUE = otorgar, FALSE = quitar
LANGUAGE plpgsql
AS $$
DECLARE
    v_id_rol     INT;
    v_id_permiso INT;
BEGIN
    IF NOT fn_tiene_permiso(p_admin, 'usuarios.editar') THEN
        RAISE EXCEPTION 'El usuario % no tiene el permiso usuarios.editar', p_admin;
    END IF;

    SELECT id_rol INTO v_id_rol FROM roles WHERE nombre = p_rol;
    IF v_id_rol IS NULL THEN RAISE EXCEPTION 'No existe el rol %', p_rol; END IF;

    SELECT id_permiso INTO v_id_permiso FROM permisos WHERE clave = p_clave;
    IF v_id_permiso IS NULL THEN RAISE EXCEPTION 'No existe el permiso %', p_clave; END IF;

    -- Protección: el Administrador no puede quedarse sin gestionar usuarios
    IF p_rol = 'Administrador' AND NOT p_otorgar AND p_clave LIKE 'usuarios.%' THEN
        RAISE EXCEPTION 'No se puede quitar % al rol Administrador', p_clave;
    END IF;

    IF p_otorgar THEN
        INSERT INTO roles_permisos (id_rol, id_permiso) VALUES (v_id_rol, v_id_permiso)
        ON CONFLICT DO NOTHING;
    ELSE
        DELETE FROM roles_permisos WHERE id_rol = v_id_rol AND id_permiso = v_id_permiso;
    END IF;
END;
$$;

--- 3. Función: resumen de bienes por estado (para la demo en el gestor)
CREATE OR REPLACE FUNCTION sp_resumen_bienes()
RETURNS TABLE (estado VARCHAR, total BIGINT) AS $$
    SELECT b.estado::VARCHAR, COUNT(*) FROM bienes b GROUP BY b.estado ORDER BY b.estado;
$$ LANGUAGE sql STABLE;

--- 4. Pruebas (ejecutar una por una)
-- 3.1 Movimiento correcto
-- CALL sp_registrar_movimiento('PON-AQUI-UN-CODIGO', 'tesoreria', 'Mantenimiento', CURRENT_DATE, 'Prueba desde pgAdmin');
-- 3.2 Usuario sin permiso (consulta no puede registrar): debe fallar y no dejar nada
-- CALL sp_registrar_movimiento('PON-AQUI-UN-CODIGO', 'consulta', 'Baja', CURRENT_DATE, 'No debe guardarse');
-- 3.3 Resumen
-- SELECT * FROM sp_resumen_bienes();
-- 3.5 Quitar y devolver un permiso desde el procedimiento
-- CALL sp_asignar_permiso('admin', 'Tesoreria', 'movimientos.registrar', FALSE);
-- CALL sp_asignar_permiso('admin', 'Tesoreria', 'movimientos.registrar', TRUE);
-- 3.4 Prueba de ROLLBACK a mano
-- BEGIN;
--   UPDATE bienes SET estado = 'Baja';
--   SELECT * FROM sp_resumen_bienes();   -- se ve el cambio
-- ROLLBACK;
-- SELECT * FROM sp_resumen_bienes();     -- todo volvió a como estaba
