--- ==========================================================================================================================================
--      TEMA: VERIFICACIÓN DE PERMISOS
--      SISTEMA: CONTROL DE BIENES MUNICIPALES - SAHUAYO         MOTOR: SQL SERVER
--      FECHA: 27 DE NOVIEMBRE DEL 2026
--      AUTOR: ______________________________
--- ==========================================================================================================================================

-- Ejecutar DESPUÉS de 06_sqlserver_seguridad.sql

USE InventarioMunicipal;
GO

---- VERIFICAR LOS PERMISOS DE LOS USUARIOS
-- resumen de permisos por rol
SELECT USER_NAME(p.grantee_principal_id) AS rol, OBJECT_NAME(p.major_id) AS tabla,
       p.permission_name AS permiso, p.state_desc AS estado
FROM sys.database_permissions p
WHERE USER_NAME(p.grantee_principal_id) LIKE 'rol[_]%' AND p.class = 1
ORDER BY rol, tabla, permiso;
GO

---- VERIFICAR LOS PERMISOS DE TESORERIA_ANA
-- cambiar de usuario
EXECUTE AS USER = 'tesoreria_ana';
-- debe funcionar
SELECT * FROM dbo.bienes;
SELECT id_usuario, usuario FROM dbo.usuarios;
-- debe FALLAR: no ve la columna password
SELECT * FROM dbo.usuarios;
--- comprobar si no puede borrar bienes (debe FALLAR: permission denied)
DELETE FROM dbo.bienes WHERE id_bien = 1;
-- instrucción para regresar al usuario original
REVERT;
GO

---- VERIFICAR LOS PERMISOS DE CONTRALORIA_PEDRO
EXECUTE AS USER = 'contraloria_pedro';
-- debe funcionar
SELECT * FROM dbo.conciliaciones;
--- comprobar si no puede modificar (debe FALLAR: es solo lectura)
UPDATE dbo.bienes SET estado = estado WHERE id_bien = 1;
REVERT;
GO

---- VERIFICAR LOS PERMISOS DE CONSULTA_MARIA
EXECUTE AS USER = 'consulta_maria';
-- debe funcionar
SELECT * FROM dbo.bienes;
--- comprobar que no ve movimientos (debe FALLAR: permission denied)
SELECT * FROM dbo.movimientos;
REVERT;
GO


-- LIMPIEZA (solo si necesitas deshacer las pruebas; descomentar):
/*
DROP USER admin_sofia, tesoreria_ana, inventarios_luis, contraloria_pedro, consulta_maria;
USE master;
DROP LOGIN admin_sofia;
DROP LOGIN tesoreria_ana;
DROP LOGIN inventarios_luis;
DROP LOGIN contraloria_pedro;
DROP LOGIN consulta_maria;
*/
