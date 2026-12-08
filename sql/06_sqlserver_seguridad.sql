--- ==========================================================================================================================================
--      TEMA: USUARIOS, ROLES, PERMISOS
--      SISTEMA: CONTROL DE BIENES MUNICIPALES - SAHUAYO         MOTOR: SQL SERVER
--      FECHA: 27 DE NOVIEMBRE DEL 2026
--      AUTOR: ______________________________
--- ==========================================================================================================================================

-- Base de datos: InventarioMunicipal. Ejecutar con un administrador (sa), con las tablas ya creadas en SQL Server.
-- Si alguna tabla aún no existe en SQL Server, créala o comenta sus líneas: cada sección termina en GO
-- para que un error en una no detenga las demás.

USE InventarioMunicipal;
GO

-- 1. Quitar permisos a PUBLIC: en SQL Server el rol public no recibe permisos sobre las tablas.
--    Esta consulta debe regresar 0 filas.
SELECT USER_NAME(grantee_principal_id) AS rol, OBJECT_NAME(major_id) AS objeto, permission_name
FROM sys.database_permissions
WHERE grantee_principal_id = DATABASE_PRINCIPAL_ID('public') AND class = 1 AND major_id > 0
  AND OBJECTPROPERTY(major_id, 'IsMSShipped') = 0;
GO


-- 2. Crear roles: rol_administrador, rol_tesoreria, rol_inventarios, rol_contraloria, rol_consulta
/*
rol_administrador: todo. Gestiona usuarios, roles, catálogos, configuración y bienes (incluida su eliminación).

rol_tesoreria: da de alta y modifica bienes, registra movimientos, administra los registros contables y ejecuta
             la conciliación físico-contable. No elimina nada, no administra usuarios ni catálogos.

rol_inventarios: da de alta y modifica bienes y registra movimientos (altas, traslados, cambios de situación).
             Consulta los catálogos. No ve registros contables ni conciliaciones y no elimina nada.

rol_contraloria: auditoría. Lee bienes, movimientos, registros contables y conciliaciones.
             No escribe, no borra y no modifica nada.

rol_consulta: solo lectura de bienes y de los catálogos con los que se muestran. No ve movimientos,
             contabilidad, conciliaciones ni usuarios.
*/

--- crear el rol_administrador
CREATE ROLE rol_administrador;

-- crear el rol_tesoreria, rol_inventarios, rol_contraloria, rol_consulta
CREATE ROLE rol_tesoreria;
CREATE ROLE rol_inventarios;
CREATE ROLE rol_contraloria;
CREATE ROLE rol_consulta;
GO


--- 3. Otorgar los permisos a los roles

-- Asignar permisos del ROL_ADMINISTRADOR (control total sobre el schema dbo)
GRANT CONTROL ON SCHEMA::dbo TO rol_administrador;
GO


/*
ESQUEMA DE PERMISOS ROL_TESORERIA
Esquema   Tabla                  Permisos
dbo       bienes                 Consultar, insertar y actualizar
dbo       movimientos            Consultar e insertar
dbo       registros_contables    Consultar, insertar y actualizar
dbo       conciliaciones         Consultar, insertar y actualizar
dbo       tipos_bien             Consultar
dbo       areas                  Consultar
dbo       edificios              Consultar
dbo       ubicaciones            Consultar
dbo       responsables           Consultar
dbo       cargos                 Consultar
dbo       usuarios               Consultar solo id_usuario y usuario (para mostrar quién registró cada operación)
*/

-- bienes consultar, insertar y actualizar
GRANT SELECT, INSERT, UPDATE ON dbo.bienes TO rol_tesoreria;
-- movimientos consultar e insertar
GRANT SELECT, INSERT ON dbo.movimientos TO rol_tesoreria;
-- registros_contables consultar, insertar y actualizar
GRANT SELECT, INSERT, UPDATE ON dbo.registros_contables TO rol_tesoreria;
-- conciliaciones consultar, insertar y actualizar
GRANT SELECT, INSERT, UPDATE ON dbo.conciliaciones TO rol_tesoreria;
-- tipos_bien consultar
GRANT SELECT ON dbo.tipos_bien TO rol_tesoreria;
-- areas consultar
GRANT SELECT ON dbo.areas TO rol_tesoreria;
-- edificios consultar
GRANT SELECT ON dbo.edificios TO rol_tesoreria;
-- ubicaciones consultar
GRANT SELECT ON dbo.ubicaciones TO rol_tesoreria;
-- responsables consultar
GRANT SELECT ON dbo.responsables TO rol_tesoreria;
-- cargos consultar
GRANT SELECT ON dbo.cargos TO rol_tesoreria;
-- usuarios consultar solo id_usuario y usuario (para mostrar quién registró cada operación)
GRANT SELECT ON dbo.usuarios (id_usuario, usuario) TO rol_tesoreria;
GO

/*
Restricciones:
*/

-- no puede eliminar bienes
DENY DELETE ON dbo.bienes TO rol_tesoreria;

-- no puede eliminar movimientos, registros contables ni conciliaciones
DENY DELETE ON dbo.movimientos TO rol_tesoreria;
DENY DELETE ON dbo.registros_contables TO rol_tesoreria;
DENY DELETE ON dbo.conciliaciones TO rol_tesoreria;

-- no puede modificar el historial de movimientos
DENY UPDATE ON dbo.movimientos TO rol_tesoreria;

-- no puede administrar los catálogos
DENY INSERT, UPDATE, DELETE ON dbo.tipos_bien TO rol_tesoreria;
DENY INSERT, UPDATE, DELETE ON dbo.areas TO rol_tesoreria;
DENY INSERT, UPDATE, DELETE ON dbo.edificios TO rol_tesoreria;
DENY INSERT, UPDATE, DELETE ON dbo.ubicaciones TO rol_tesoreria;
DENY INSERT, UPDATE, DELETE ON dbo.responsables TO rol_tesoreria;
DENY INSERT, UPDATE, DELETE ON dbo.cargos TO rol_tesoreria;

-- no puede administrar usuarios
DENY INSERT, UPDATE, DELETE ON dbo.usuarios TO rol_tesoreria;

-- no puede ver las contraseñas
DENY SELECT ON dbo.usuarios (password) TO rol_tesoreria;

GO


/*
ESQUEMA DE PERMISOS ROL_INVENTARIOS
Esquema   Tabla                  Permisos
dbo       bienes                 Consultar, insertar y actualizar
dbo       movimientos            Consultar e insertar
dbo       tipos_bien             Consultar
dbo       areas                  Consultar
dbo       edificios              Consultar
dbo       ubicaciones            Consultar
dbo       responsables           Consultar
dbo       cargos                 Consultar
dbo       usuarios               Consultar solo id_usuario y usuario
*/

-- bienes consultar, insertar y actualizar
GRANT SELECT, INSERT, UPDATE ON dbo.bienes TO rol_inventarios;
-- movimientos consultar e insertar
GRANT SELECT, INSERT ON dbo.movimientos TO rol_inventarios;
-- tipos_bien consultar
GRANT SELECT ON dbo.tipos_bien TO rol_inventarios;
-- areas consultar
GRANT SELECT ON dbo.areas TO rol_inventarios;
-- edificios consultar
GRANT SELECT ON dbo.edificios TO rol_inventarios;
-- ubicaciones consultar
GRANT SELECT ON dbo.ubicaciones TO rol_inventarios;
-- responsables consultar
GRANT SELECT ON dbo.responsables TO rol_inventarios;
-- cargos consultar
GRANT SELECT ON dbo.cargos TO rol_inventarios;
-- usuarios consultar solo id_usuario y usuario
GRANT SELECT ON dbo.usuarios (id_usuario, usuario) TO rol_inventarios;
GO

/*
Restricciones:
*/

-- no puede eliminar bienes
DENY DELETE ON dbo.bienes TO rol_inventarios;

-- no puede modificar ni eliminar el historial de movimientos
DENY UPDATE, DELETE ON dbo.movimientos TO rol_inventarios;

-- no puede ver ni modificar la información contable ni las conciliaciones
DENY SELECT, INSERT, UPDATE, DELETE ON dbo.registros_contables TO rol_inventarios;
DENY SELECT, INSERT, UPDATE, DELETE ON dbo.conciliaciones TO rol_inventarios;

-- no puede administrar los catálogos
DENY INSERT, UPDATE, DELETE ON dbo.tipos_bien TO rol_inventarios;
DENY INSERT, UPDATE, DELETE ON dbo.areas TO rol_inventarios;
DENY INSERT, UPDATE, DELETE ON dbo.edificios TO rol_inventarios;
DENY INSERT, UPDATE, DELETE ON dbo.ubicaciones TO rol_inventarios;
DENY INSERT, UPDATE, DELETE ON dbo.responsables TO rol_inventarios;
DENY INSERT, UPDATE, DELETE ON dbo.cargos TO rol_inventarios;

-- no puede administrar usuarios
DENY INSERT, UPDATE, DELETE ON dbo.usuarios TO rol_inventarios;

-- no puede ver las contraseñas
DENY SELECT ON dbo.usuarios (password) TO rol_inventarios;

GO


/*
ESQUEMA DE PERMISOS ROL_CONTRALORIA
Esquema   Tabla                  Permisos
dbo       bienes                 Consultar
dbo       movimientos            Consultar
dbo       registros_contables    Consultar
dbo       conciliaciones         Consultar
dbo       tipos_bien             Consultar
dbo       areas                  Consultar
dbo       edificios              Consultar
dbo       ubicaciones            Consultar
dbo       responsables           Consultar
dbo       cargos                 Consultar
dbo       usuarios               Consultar solo id_usuario y usuario
*/

-- bienes consultar
GRANT SELECT ON dbo.bienes TO rol_contraloria;
-- movimientos consultar
GRANT SELECT ON dbo.movimientos TO rol_contraloria;
-- registros_contables consultar
GRANT SELECT ON dbo.registros_contables TO rol_contraloria;
-- conciliaciones consultar
GRANT SELECT ON dbo.conciliaciones TO rol_contraloria;
-- tipos_bien consultar
GRANT SELECT ON dbo.tipos_bien TO rol_contraloria;
-- areas consultar
GRANT SELECT ON dbo.areas TO rol_contraloria;
-- edificios consultar
GRANT SELECT ON dbo.edificios TO rol_contraloria;
-- ubicaciones consultar
GRANT SELECT ON dbo.ubicaciones TO rol_contraloria;
-- responsables consultar
GRANT SELECT ON dbo.responsables TO rol_contraloria;
-- cargos consultar
GRANT SELECT ON dbo.cargos TO rol_contraloria;
-- usuarios consultar solo id_usuario y usuario
GRANT SELECT ON dbo.usuarios (id_usuario, usuario) TO rol_contraloria;
GO

/*
Restricciones:
*/

-- solo lectura: no inserta, no actualiza y no elimina en ninguna tabla
DENY INSERT, UPDATE, DELETE ON dbo.bienes TO rol_contraloria;
DENY INSERT, UPDATE, DELETE ON dbo.movimientos TO rol_contraloria;
DENY INSERT, UPDATE, DELETE ON dbo.registros_contables TO rol_contraloria;
DENY INSERT, UPDATE, DELETE ON dbo.conciliaciones TO rol_contraloria;
DENY INSERT, UPDATE, DELETE ON dbo.tipos_bien TO rol_contraloria;
DENY INSERT, UPDATE, DELETE ON dbo.areas TO rol_contraloria;
DENY INSERT, UPDATE, DELETE ON dbo.edificios TO rol_contraloria;
DENY INSERT, UPDATE, DELETE ON dbo.ubicaciones TO rol_contraloria;
DENY INSERT, UPDATE, DELETE ON dbo.responsables TO rol_contraloria;
DENY INSERT, UPDATE, DELETE ON dbo.cargos TO rol_contraloria;
DENY INSERT, UPDATE, DELETE ON dbo.usuarios TO rol_contraloria;

-- no puede ver las contraseñas
DENY SELECT ON dbo.usuarios (password) TO rol_contraloria;

GO


/*
ESQUEMA DE PERMISOS ROL_CONSULTA
Esquema   Tabla                  Permisos
dbo       bienes                 Consultar
dbo       tipos_bien             Consultar
dbo       areas                  Consultar
dbo       edificios              Consultar
dbo       ubicaciones            Consultar
dbo       responsables           Consultar
dbo       cargos                 Consultar
*/

-- bienes consultar
GRANT SELECT ON dbo.bienes TO rol_consulta;
-- tipos_bien consultar
GRANT SELECT ON dbo.tipos_bien TO rol_consulta;
-- areas consultar
GRANT SELECT ON dbo.areas TO rol_consulta;
-- edificios consultar
GRANT SELECT ON dbo.edificios TO rol_consulta;
-- ubicaciones consultar
GRANT SELECT ON dbo.ubicaciones TO rol_consulta;
-- responsables consultar
GRANT SELECT ON dbo.responsables TO rol_consulta;
-- cargos consultar
GRANT SELECT ON dbo.cargos TO rol_consulta;
GO

/*
Restricciones:
*/

-- solo lectura: no inserta, no actualiza y no elimina
DENY INSERT, UPDATE, DELETE ON dbo.bienes TO rol_consulta;
DENY INSERT, UPDATE, DELETE ON dbo.tipos_bien TO rol_consulta;
DENY INSERT, UPDATE, DELETE ON dbo.areas TO rol_consulta;
DENY INSERT, UPDATE, DELETE ON dbo.edificios TO rol_consulta;
DENY INSERT, UPDATE, DELETE ON dbo.ubicaciones TO rol_consulta;
DENY INSERT, UPDATE, DELETE ON dbo.responsables TO rol_consulta;
DENY INSERT, UPDATE, DELETE ON dbo.cargos TO rol_consulta;

-- no ve movimientos, contabilidad, conciliaciones ni usuarios
DENY SELECT, INSERT, UPDATE, DELETE ON dbo.movimientos TO rol_consulta;
DENY SELECT, INSERT, UPDATE, DELETE ON dbo.registros_contables TO rol_consulta;
DENY SELECT, INSERT, UPDATE, DELETE ON dbo.conciliaciones TO rol_consulta;
DENY SELECT, INSERT, UPDATE, DELETE ON dbo.usuarios TO rol_consulta;

GO


--- 4. Crear usuarios con cada rol (CAMBIAR las contraseñas antes de usarlos en serio)
USE master;
GO
CREATE LOGIN admin_sofia WITH PASSWORD = 'CambiaEstaClave#Admin1', CHECK_POLICY = ON;
CREATE LOGIN tesoreria_ana WITH PASSWORD = 'CambiaEstaClave#Tes1', CHECK_POLICY = ON;
CREATE LOGIN inventarios_luis WITH PASSWORD = 'CambiaEstaClave#Inv1', CHECK_POLICY = ON;
CREATE LOGIN contraloria_pedro WITH PASSWORD = 'CambiaEstaClave#Con1', CHECK_POLICY = ON;
CREATE LOGIN consulta_maria WITH PASSWORD = 'CambiaEstaClave#Cns1', CHECK_POLICY = ON;
GO

USE InventarioMunicipal;
GO
CREATE USER admin_sofia FOR LOGIN admin_sofia;
CREATE USER tesoreria_ana FOR LOGIN tesoreria_ana;
CREATE USER inventarios_luis FOR LOGIN inventarios_luis;
CREATE USER contraloria_pedro FOR LOGIN contraloria_pedro;
CREATE USER consulta_maria FOR LOGIN consulta_maria;
GO

--- 5. asignar el rol a cada usuario
ALTER ROLE rol_administrador ADD MEMBER admin_sofia;
ALTER ROLE rol_tesoreria ADD MEMBER tesoreria_ana;
ALTER ROLE rol_inventarios ADD MEMBER inventarios_luis;
ALTER ROLE rol_contraloria ADD MEMBER contraloria_pedro;
ALTER ROLE rol_consulta ADD MEMBER consulta_maria;
GO
