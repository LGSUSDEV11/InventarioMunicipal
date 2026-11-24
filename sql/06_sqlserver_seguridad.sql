--- ==========================================================================================================================================
--      TEMA: USUARIOS, ROLES, PERMISOS (SEGURIDAD A NIVEL DE BASE DE DATOS)
--      SISTEMA: CONTROL DE BIENES MUNICIPALES - SAHUAYO
--      MOTOR: SQL SERVER                BASE DE DATOS: InventarioMunicipal
--      FECHA: 24 DE NOVIEMBRE DEL 2026
--      AUTOR: ______________________________
--- ==========================================================================================================================================
-- Ejecutar UNA VEZ con un usuario administrador (sa) y con las tablas ya creadas en SQL Server.
-- Tablas del sistema: usuarios, cargos, responsables, areas, edificios, ubicaciones, tipos_bien, bienes,
--                     registros_contables, conciliaciones, movimientos
-- Misma matriz de roles que sql/05_postgresql_seguridad.sql, para que ambos motores se comporten igual.
-- Si alguna tabla aun no existe en SQL Server, crea la tabla o comenta sus lineas: cada seccion termina en GO
-- para que un error en una no detenga las demas.

USE InventarioMunicipal;
GO

-- 1. Quitar los permisos a PUBLIC: en SQL Server el rol public no recibe permisos sobre las tablas.
--    Esta consulta debe regresar 0 filas (si regresa alguna, se quita con REVOKE ... FROM public).
SELECT USER_NAME(grantee_principal_id) AS rol, OBJECT_NAME(major_id) AS objeto, permission_name
FROM sys.database_permissions
WHERE grantee_principal_id = DATABASE_PRINCIPAL_ID('public') AND class = 1 AND major_id > 0
  AND OBJECTPROPERTY(major_id, 'IsMSShipped') = 0;
GO


-- 2. Crear roles: rol_administrador, rol_tesoreria, rol_inventarios, rol_contraloria, rol_consulta
/*
rol_administrador: todo. Gestiona usuarios, roles, catalogos, configuracion y bienes (incluida su eliminacion).

rol_tesoreria: da de alta y modifica bienes, registra movimientos, administra los registros contables y
               ejecuta la conciliacion fisico-contable. No elimina nada, no administra usuarios ni catalogos.

rol_inventarios: da de alta y modifica bienes y registra movimientos (altas, traslados, cambios de situacion).
                 Consulta los catalogos. No ve registros contables ni conciliaciones, no elimina nada.

rol_contraloria: auditoria. Lee bienes, movimientos, registros contables y conciliaciones.
                 No escribe, no borra y no modifica nada.

rol_consulta: solo lectura de bienes y de los catalogos con los que se muestran. No ve movimientos,
              contabilidad, conciliaciones ni usuarios.
*/

CREATE ROLE rol_administrador;
CREATE ROLE rol_tesoreria;
CREATE ROLE rol_inventarios;
CREATE ROLE rol_contraloria;
CREATE ROLE rol_consulta;
GO


--- 3. Otorgar los permisos a los roles

-- Asignar permisos del ROL_ADMINISTRADOR (control total sobre el esquema dbo)
GRANT CONTROL ON SCHEMA::dbo TO rol_administrador;
GO


/*
ESQUEMA DE PERMISOS ROL_TESORERIA
Esquema   Tabla                  Permisos
dbo       bienes                 Consultar, insertar y actualizar
dbo       movimientos            Consultar e insertar
dbo       registros_contables    Consultar, insertar y actualizar
dbo       conciliaciones         Consultar, insertar y actualizar
dbo       tipos_bien, areas, edificios, ubicaciones, responsables, cargos    Consultar
dbo       usuarios               Consultar solo id_usuario y usuario (para mostrar quien registro cada operacion)
*/

-- catalogos de solo lectura
GRANT SELECT ON dbo.tipos_bien    TO rol_tesoreria;
GRANT SELECT ON dbo.areas         TO rol_tesoreria;
GRANT SELECT ON dbo.edificios     TO rol_tesoreria;
GRANT SELECT ON dbo.ubicaciones   TO rol_tesoreria;
GRANT SELECT ON dbo.responsables  TO rol_tesoreria;
GRANT SELECT ON dbo.cargos        TO rol_tesoreria;
-- bienes y movimientos
GRANT SELECT, INSERT, UPDATE ON dbo.bienes TO rol_tesoreria;
GRANT SELECT, INSERT ON dbo.movimientos TO rol_tesoreria;
-- contabilidad y conciliacion
GRANT SELECT, INSERT, UPDATE ON dbo.registros_contables TO rol_tesoreria;
GRANT SELECT, INSERT, UPDATE ON dbo.conciliaciones TO rol_tesoreria;
-- usuarios: sin acceso a la columna password
GRANT SELECT ON dbo.usuarios (id_usuario, usuario) TO rol_tesoreria;
GO

/*
Restricciones:
*/

-- no puede eliminar bienes, movimientos, registros contables ni conciliaciones
DENY DELETE ON dbo.bienes TO rol_tesoreria;
DENY DELETE ON dbo.movimientos TO rol_tesoreria;
DENY DELETE ON dbo.registros_contables TO rol_tesoreria;
DENY DELETE ON dbo.conciliaciones TO rol_tesoreria;

-- no puede modificar el historial de movimientos
DENY UPDATE ON dbo.movimientos TO rol_tesoreria;

-- no puede administrar catalogos
DENY INSERT, UPDATE, DELETE ON dbo.tipos_bien   TO rol_tesoreria;
DENY INSERT, UPDATE, DELETE ON dbo.areas        TO rol_tesoreria;
DENY INSERT, UPDATE, DELETE ON dbo.edificios    TO rol_tesoreria;
DENY INSERT, UPDATE, DELETE ON dbo.ubicaciones  TO rol_tesoreria;
DENY INSERT, UPDATE, DELETE ON dbo.responsables TO rol_tesoreria;
DENY INSERT, UPDATE, DELETE ON dbo.cargos       TO rol_tesoreria;

-- no puede administrar usuarios ni ver contrasenas
DENY INSERT, UPDATE, DELETE ON dbo.usuarios TO rol_tesoreria;
DENY SELECT ON dbo.usuarios (password) TO rol_tesoreria;
GO


/*
ESQUEMA DE PERMISOS ROL_INVENTARIOS
Esquema   Tabla                  Permisos
dbo       bienes                 Consultar, insertar y actualizar
dbo       movimientos            Consultar e insertar
dbo       tipos_bien, areas, edificios, ubicaciones, responsables, cargos    Consultar
dbo       usuarios               Consultar solo id_usuario y usuario
dbo       registros_contables, conciliaciones                                Sin acceso
*/

GRANT SELECT ON dbo.tipos_bien    TO rol_inventarios;
GRANT SELECT ON dbo.areas         TO rol_inventarios;
GRANT SELECT ON dbo.edificios     TO rol_inventarios;
GRANT SELECT ON dbo.ubicaciones   TO rol_inventarios;
GRANT SELECT ON dbo.responsables  TO rol_inventarios;
GRANT SELECT ON dbo.cargos        TO rol_inventarios;
GRANT SELECT, INSERT, UPDATE ON dbo.bienes TO rol_inventarios;
GRANT SELECT, INSERT ON dbo.movimientos TO rol_inventarios;
GRANT SELECT ON dbo.usuarios (id_usuario, usuario) TO rol_inventarios;
GO

/*
Restricciones:
*/

-- no puede eliminar bienes ni movimientos, ni modificar el historial de movimientos
DENY DELETE ON dbo.bienes TO rol_inventarios;
DENY UPDATE, DELETE ON dbo.movimientos TO rol_inventarios;

-- no puede ver ni modificar la informacion contable ni las conciliaciones
DENY SELECT, INSERT, UPDATE, DELETE ON dbo.registros_contables TO rol_inventarios;
DENY SELECT, INSERT, UPDATE, DELETE ON dbo.conciliaciones TO rol_inventarios;

-- no puede administrar catalogos
DENY INSERT, UPDATE, DELETE ON dbo.tipos_bien   TO rol_inventarios;
DENY INSERT, UPDATE, DELETE ON dbo.areas        TO rol_inventarios;
DENY INSERT, UPDATE, DELETE ON dbo.edificios    TO rol_inventarios;
DENY INSERT, UPDATE, DELETE ON dbo.ubicaciones  TO rol_inventarios;
DENY INSERT, UPDATE, DELETE ON dbo.responsables TO rol_inventarios;
DENY INSERT, UPDATE, DELETE ON dbo.cargos       TO rol_inventarios;

-- no puede administrar usuarios ni ver contrasenas
DENY INSERT, UPDATE, DELETE ON dbo.usuarios TO rol_inventarios;
DENY SELECT ON dbo.usuarios (password) TO rol_inventarios;
GO


/*
ESQUEMA DE PERMISOS ROL_CONTRALORIA
Esquema   Tabla                  Permisos
dbo       bienes, movimientos, registros_contables, conciliaciones        Consultar
dbo       tipos_bien, areas, edificios, ubicaciones, responsables, cargos Consultar
dbo       usuarios               Consultar solo id_usuario y usuario
*/

-- db_datareader da lectura de todas las tablas; despues se le niega lo que no debe ver
ALTER ROLE db_datareader ADD MEMBER rol_contraloria;
GRANT SELECT ON dbo.usuarios (id_usuario, usuario) TO rol_contraloria;
GO

/*
Restricciones:
*/

-- solo lectura: no inserta, no actualiza y no elimina en ninguna tabla
DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo TO rol_contraloria;

-- no ve contrasenas (DENY tiene prioridad sobre db_datareader)
DENY SELECT ON dbo.usuarios (password) TO rol_contraloria;
GO


/*
ESQUEMA DE PERMISOS ROL_CONSULTA
Esquema   Tabla                  Permisos
dbo       bienes, tipos_bien, areas, edificios, ubicaciones, responsables, cargos    Consultar
*/

GRANT SELECT ON dbo.bienes        TO rol_consulta;
GRANT SELECT ON dbo.tipos_bien    TO rol_consulta;
GRANT SELECT ON dbo.areas         TO rol_consulta;
GRANT SELECT ON dbo.edificios     TO rol_consulta;
GRANT SELECT ON dbo.ubicaciones   TO rol_consulta;
GRANT SELECT ON dbo.responsables  TO rol_consulta;
GRANT SELECT ON dbo.cargos        TO rol_consulta;
GO

/*
Restricciones:
*/

-- solo lectura
DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo TO rol_consulta;

-- no ve movimientos, contabilidad, conciliaciones ni usuarios
DENY SELECT ON dbo.movimientos TO rol_consulta;
DENY SELECT ON dbo.registros_contables TO rol_consulta;
DENY SELECT ON dbo.conciliaciones TO rol_consulta;
DENY SELECT ON dbo.usuarios TO rol_consulta;
GO


--- 4. Crear usuarios de prueba, uno por rol (CAMBIAR las contrasenas antes de usarlos en serio)
USE master;
GO
CREATE LOGIN admin_prueba       WITH PASSWORD = 'CambiaEstaClave#Admin1',       CHECK_POLICY = ON;
CREATE LOGIN tesoreria_prueba   WITH PASSWORD = 'CambiaEstaClave#Tesoreria1',   CHECK_POLICY = ON;
CREATE LOGIN inventarios_prueba WITH PASSWORD = 'CambiaEstaClave#Inventarios1', CHECK_POLICY = ON;
CREATE LOGIN contraloria_prueba WITH PASSWORD = 'CambiaEstaClave#Contraloria1', CHECK_POLICY = ON;
CREATE LOGIN consulta_prueba    WITH PASSWORD = 'CambiaEstaClave#Consulta1',    CHECK_POLICY = ON;
GO

USE InventarioMunicipal;
GO
CREATE USER admin_prueba       FOR LOGIN admin_prueba;
CREATE USER tesoreria_prueba   FOR LOGIN tesoreria_prueba;
CREATE USER inventarios_prueba FOR LOGIN inventarios_prueba;
CREATE USER contraloria_prueba FOR LOGIN contraloria_prueba;
CREATE USER consulta_prueba    FOR LOGIN consulta_prueba;
GO

--- 5. asignar el rol a cada usuario
ALTER ROLE rol_administrador ADD MEMBER admin_prueba;
ALTER ROLE rol_tesoreria     ADD MEMBER tesoreria_prueba;
ALTER ROLE rol_inventarios   ADD MEMBER inventarios_prueba;
ALTER ROLE rol_contraloria   ADD MEMBER contraloria_prueba;
ALTER ROLE rol_consulta      ADD MEMBER consulta_prueba;
GO


---- VERIFICAR LOS PERMISOS (EXECUTE AS permite probar como otro usuario; REVERT regresa)
-- resumen de permisos por rol
SELECT USER_NAME(p.grantee_principal_id) AS rol, OBJECT_NAME(p.major_id) AS tabla,
       p.permission_name AS permiso, p.state_desc AS estado
FROM sys.database_permissions p
WHERE USER_NAME(p.grantee_principal_id) LIKE 'rol[_]%' AND p.class = 1
ORDER BY rol, tabla, permiso;
GO

-- TESORERIA
EXECUTE AS USER = 'tesoreria_prueba';
SELECT * FROM dbo.bienes;                                  -- debe funcionar
SELECT id_usuario, usuario FROM dbo.usuarios;              -- debe funcionar
SELECT * FROM dbo.usuarios;                                -- debe FALLAR: no ve la columna password
DELETE FROM dbo.bienes WHERE id_bien = 1;                  -- debe FALLAR: permission denied
REVERT;
GO

-- CONTRALORIA
EXECUTE AS USER = 'contraloria_prueba';
SELECT * FROM dbo.conciliaciones;                          -- debe funcionar
UPDATE dbo.bienes SET estado = estado WHERE id_bien = 1;   -- debe FALLAR: es solo lectura
REVERT;
GO

-- CONSULTA
EXECUTE AS USER = 'consulta_prueba';
SELECT * FROM dbo.bienes;                                  -- debe funcionar
SELECT * FROM dbo.movimientos;                             -- debe FALLAR: sin acceso
REVERT;
GO


--- 6. LIMPIEZA (solo si necesitas deshacer las pruebas)
/*
DROP USER admin_prueba, tesoreria_prueba, inventarios_prueba, contraloria_prueba, consulta_prueba;
USE master;
DROP LOGIN admin_prueba; DROP LOGIN tesoreria_prueba; DROP LOGIN inventarios_prueba;
DROP LOGIN contraloria_prueba; DROP LOGIN consulta_prueba;
*/
