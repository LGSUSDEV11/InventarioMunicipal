--- ==========================================================================================================================================
--      TEMA: VERIFICACIÓN DE PERMISOS
--      SISTEMA: CONTROL DE BIENES MUNICIPALES - SAHUAYO         MOTOR: POSTGRESQL
--      FECHA: 27 DE NOVIEMBRE DEL 2026
--      AUTOR: ______________________________
--- ==========================================================================================================================================

-- Ejecutar DESPUÉS de 05_postgresql_seguridad.sql

---- VERIFICAR LOS PERMISOS DE LOS USUARIOS
-- resumen de permisos de tabla por rol
select grantee, table_name, string_agg(privilege_type, ', ' order by privilege_type) as permisos
from information_schema.role_table_grants where grantee like 'rol\_%'
group by grantee, table_name order by grantee, table_name;

---- VERIFICAR LOS PERMISOS DE TESORERIA_ANA
-- cambiar el rol
set role tesoreria_ana;
-- prueba de consulta de bienes (debe funcionar)
select * from bienes;
-- debe funcionar: solo ve id_usuario y usuario
select id_usuario, usuario from usuarios;
-- debe FALLAR: no ve la columna password
select * from usuarios;
--- comprobar si no puede borrar bienes (debe FALLAR: permission denied)
delete from bienes where id_bien = 1;
--instruccion para resetear el rol (regresar)
reset role;

---- VERIFICAR LOS PERMISOS DE CONTRALORIA_PEDRO
set role contraloria_pedro;
-- debe funcionar
select * from conciliaciones;
--- comprobar si no puede modificar (debe FALLAR: es solo lectura)
update bienes set estado = estado where id_bien = 1;
reset role;

---- VERIFICAR LOS PERMISOS DE CONSULTA_MARIA
set role consulta_maria;
-- debe funcionar
select * from bienes;
--- comprobar que no ve movimientos (debe FALLAR: permission denied)
select * from movimientos;
reset role;


-- LIMPIEZA (solo si necesitas deshacer las pruebas; descomentar):
/*
drop owned by admin_sofia, tesoreria_ana, inventarios_luis, contraloria_pedro, consulta_maria;
drop role admin_sofia, tesoreria_ana, inventarios_luis, contraloria_pedro, consulta_maria;
*/
