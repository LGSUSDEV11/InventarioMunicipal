--- ==========================================================================================================================================
--      TEMA: USUARIOS, ROLES, PERMISOS
--      SISTEMA: CONTROL DE BIENES MUNICIPALES - SAHUAYO         MOTOR: POSTGRESQL
--      FECHA: 27 DE NOVIEMBRE DEL 2026
--      AUTOR: ______________________________
--- ==========================================================================================================================================

-- Base de datos: "InventarioMunicipal". Ejecutar con el superusuario (postgres), con las tablas ya creadas.
-- Tablas: usuarios, cargos, responsables, areas, edificios, ubicaciones, tipos_bien, bienes,
--         registros_contables, conciliaciones, movimientos


-- 1. Quitar el superusuario a Postgres (nadie entra a la base si no se le otorga expresamente)
revoke all on database "InventarioMunicipal" from public;


-- 2. Quitar los permisos al schema
revoke all on schema public from public;

-- 3. Crear roles: rol_administrador, rol_tesoreria, rol_inventarios, rol_contraloria, rol_consulta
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
-- si el rol ya existe (por ejemplo de otra práctica) se reutiliza y no se vuelve a crear
do $$
begin
    if not exists (select 1 from pg_roles where rolname = 'rol_administrador') then
        create role rol_administrador NOLOGIN;
    end if;
end $$;
alter database "InventarioMunicipal" owner to rol_administrador;

-- crear el rol_tesoreria, rol_inventarios, rol_contraloria, rol_consulta
create role rol_tesoreria NOLOGIN;
create role rol_inventarios NOLOGIN;
create role rol_contraloria NOLOGIN;
create role rol_consulta NOLOGIN;


--- 4. Otorgar los permisos a los roles

-- Permiso para conectarse a la base de datos y usar el schema (todos los roles)
grant connect on database "InventarioMunicipal" to rol_administrador;
grant usage on schema public to rol_administrador;
grant connect on database "InventarioMunicipal" to rol_tesoreria;
grant usage on schema public to rol_tesoreria;
grant connect on database "InventarioMunicipal" to rol_inventarios;
grant usage on schema public to rol_inventarios;
grant connect on database "InventarioMunicipal" to rol_contraloria;
grant usage on schema public to rol_contraloria;
grant connect on database "InventarioMunicipal" to rol_consulta;
grant usage on schema public to rol_consulta;

-- Asignar permisos y schemas de la base de datos ROL_ADMINISTRADOR
alter schema public owner to rol_administrador;
-- asignar permisos
grant all privileges on database "InventarioMunicipal" to rol_administrador;
-- asignar schemas
grant all privileges on schema public to rol_administrador;
-- asignar tablas y secuencias
grant all privileges on all tables in schema public to rol_administrador;
grant all privileges on all sequences in schema public to rol_administrador;


/*
ESQUEMA DE PERMISOS ROL_TESORERIA
Esquema   Tabla                  Permisos
public    bienes                 Consultar, insertar y actualizar
public    movimientos            Consultar e insertar
public    registros_contables    Consultar, insertar y actualizar
public    conciliaciones         Consultar, insertar y actualizar
public    tipos_bien             Consultar
public    areas                  Consultar
public    edificios              Consultar
public    ubicaciones            Consultar
public    responsables           Consultar
public    cargos                 Consultar
public    usuarios               Consultar solo id_usuario y usuario (para mostrar quién registró cada operación)
*/

-- bienes consultar, insertar y actualizar
grant select, insert, update on public.bienes to rol_tesoreria;
-- movimientos consultar e insertar
grant select, insert on public.movimientos to rol_tesoreria;
-- registros_contables consultar, insertar y actualizar
grant select, insert, update on public.registros_contables to rol_tesoreria;
-- conciliaciones consultar, insertar y actualizar
grant select, insert, update on public.conciliaciones to rol_tesoreria;
-- tipos_bien consultar
grant select on public.tipos_bien to rol_tesoreria;
-- areas consultar
grant select on public.areas to rol_tesoreria;
-- edificios consultar
grant select on public.edificios to rol_tesoreria;
-- ubicaciones consultar
grant select on public.ubicaciones to rol_tesoreria;
-- responsables consultar
grant select on public.responsables to rol_tesoreria;
-- cargos consultar
grant select on public.cargos to rol_tesoreria;
-- usuarios consultar solo id_usuario y usuario (para mostrar quién registró cada operación)
grant select (id_usuario, usuario) on public.usuarios to rol_tesoreria;
-- las columnas serial necesitan permiso sobre su secuencia para poder insertar
grant usage, select on all sequences in schema public to rol_tesoreria;

/*
Restricciones:
*/

-- no puede eliminar bienes
revoke delete on table public.bienes from rol_tesoreria;

-- no puede eliminar movimientos, registros contables ni conciliaciones
revoke delete on table public.movimientos from rol_tesoreria;
revoke delete on table public.registros_contables from rol_tesoreria;
revoke delete on table public.conciliaciones from rol_tesoreria;

-- no puede modificar el historial de movimientos
revoke update on table public.movimientos from rol_tesoreria;

-- no puede administrar los catálogos
revoke insert, update, delete on table public.tipos_bien from rol_tesoreria;
revoke insert, update, delete on table public.areas from rol_tesoreria;
revoke insert, update, delete on table public.edificios from rol_tesoreria;
revoke insert, update, delete on table public.ubicaciones from rol_tesoreria;
revoke insert, update, delete on table public.responsables from rol_tesoreria;
revoke insert, update, delete on table public.cargos from rol_tesoreria;

-- no puede administrar usuarios
revoke insert, update, delete on table public.usuarios from rol_tesoreria;

-- no puede ver las contraseñas
revoke select (password) on table public.usuarios from rol_tesoreria;


/*
ESQUEMA DE PERMISOS ROL_INVENTARIOS
Esquema   Tabla                  Permisos
public    bienes                 Consultar, insertar y actualizar
public    movimientos            Consultar e insertar
public    tipos_bien             Consultar
public    areas                  Consultar
public    edificios              Consultar
public    ubicaciones            Consultar
public    responsables           Consultar
public    cargos                 Consultar
public    usuarios               Consultar solo id_usuario y usuario
*/

-- bienes consultar, insertar y actualizar
grant select, insert, update on public.bienes to rol_inventarios;
-- movimientos consultar e insertar
grant select, insert on public.movimientos to rol_inventarios;
-- tipos_bien consultar
grant select on public.tipos_bien to rol_inventarios;
-- areas consultar
grant select on public.areas to rol_inventarios;
-- edificios consultar
grant select on public.edificios to rol_inventarios;
-- ubicaciones consultar
grant select on public.ubicaciones to rol_inventarios;
-- responsables consultar
grant select on public.responsables to rol_inventarios;
-- cargos consultar
grant select on public.cargos to rol_inventarios;
-- usuarios consultar solo id_usuario y usuario
grant select (id_usuario, usuario) on public.usuarios to rol_inventarios;
-- las columnas serial necesitan permiso sobre su secuencia para poder insertar
grant usage, select on all sequences in schema public to rol_inventarios;

/*
Restricciones:
*/

-- no puede eliminar bienes
revoke delete on table public.bienes from rol_inventarios;

-- no puede modificar ni eliminar el historial de movimientos
revoke update, delete on table public.movimientos from rol_inventarios;

-- no puede ver ni modificar la información contable ni las conciliaciones
revoke all on table public.registros_contables from rol_inventarios;
revoke all on table public.conciliaciones from rol_inventarios;

-- no puede administrar los catálogos
revoke insert, update, delete on table public.tipos_bien from rol_inventarios;
revoke insert, update, delete on table public.areas from rol_inventarios;
revoke insert, update, delete on table public.edificios from rol_inventarios;
revoke insert, update, delete on table public.ubicaciones from rol_inventarios;
revoke insert, update, delete on table public.responsables from rol_inventarios;
revoke insert, update, delete on table public.cargos from rol_inventarios;

-- no puede administrar usuarios
revoke insert, update, delete on table public.usuarios from rol_inventarios;

-- no puede ver las contraseñas
revoke select (password) on table public.usuarios from rol_inventarios;


/*
ESQUEMA DE PERMISOS ROL_CONTRALORIA
Esquema   Tabla                  Permisos
public    bienes                 Consultar
public    movimientos            Consultar
public    registros_contables    Consultar
public    conciliaciones         Consultar
public    tipos_bien             Consultar
public    areas                  Consultar
public    edificios              Consultar
public    ubicaciones            Consultar
public    responsables           Consultar
public    cargos                 Consultar
public    usuarios               Consultar solo id_usuario y usuario
*/

-- bienes consultar
grant select on public.bienes to rol_contraloria;
-- movimientos consultar
grant select on public.movimientos to rol_contraloria;
-- registros_contables consultar
grant select on public.registros_contables to rol_contraloria;
-- conciliaciones consultar
grant select on public.conciliaciones to rol_contraloria;
-- tipos_bien consultar
grant select on public.tipos_bien to rol_contraloria;
-- areas consultar
grant select on public.areas to rol_contraloria;
-- edificios consultar
grant select on public.edificios to rol_contraloria;
-- ubicaciones consultar
grant select on public.ubicaciones to rol_contraloria;
-- responsables consultar
grant select on public.responsables to rol_contraloria;
-- cargos consultar
grant select on public.cargos to rol_contraloria;
-- usuarios consultar solo id_usuario y usuario
grant select (id_usuario, usuario) on public.usuarios to rol_contraloria;

/*
Restricciones:
*/

-- solo lectura: no inserta, no actualiza y no elimina en ninguna tabla
revoke insert, update, delete on table public.bienes from rol_contraloria;
revoke insert, update, delete on table public.movimientos from rol_contraloria;
revoke insert, update, delete on table public.registros_contables from rol_contraloria;
revoke insert, update, delete on table public.conciliaciones from rol_contraloria;
revoke insert, update, delete on table public.tipos_bien from rol_contraloria;
revoke insert, update, delete on table public.areas from rol_contraloria;
revoke insert, update, delete on table public.edificios from rol_contraloria;
revoke insert, update, delete on table public.ubicaciones from rol_contraloria;
revoke insert, update, delete on table public.responsables from rol_contraloria;
revoke insert, update, delete on table public.cargos from rol_contraloria;
revoke insert, update, delete on table public.usuarios from rol_contraloria;

-- no puede ver las contraseñas
revoke select (password) on table public.usuarios from rol_contraloria;


/*
ESQUEMA DE PERMISOS ROL_CONSULTA
Esquema   Tabla                  Permisos
public    bienes                 Consultar
public    tipos_bien             Consultar
public    areas                  Consultar
public    edificios              Consultar
public    ubicaciones            Consultar
public    responsables           Consultar
public    cargos                 Consultar
*/

-- bienes consultar
grant select on public.bienes to rol_consulta;
-- tipos_bien consultar
grant select on public.tipos_bien to rol_consulta;
-- areas consultar
grant select on public.areas to rol_consulta;
-- edificios consultar
grant select on public.edificios to rol_consulta;
-- ubicaciones consultar
grant select on public.ubicaciones to rol_consulta;
-- responsables consultar
grant select on public.responsables to rol_consulta;
-- cargos consultar
grant select on public.cargos to rol_consulta;

/*
Restricciones:
*/

-- solo lectura: no inserta, no actualiza y no elimina
revoke insert, update, delete on table public.bienes from rol_consulta;
revoke insert, update, delete on table public.tipos_bien from rol_consulta;
revoke insert, update, delete on table public.areas from rol_consulta;
revoke insert, update, delete on table public.edificios from rol_consulta;
revoke insert, update, delete on table public.ubicaciones from rol_consulta;
revoke insert, update, delete on table public.responsables from rol_consulta;
revoke insert, update, delete on table public.cargos from rol_consulta;

-- no ve movimientos, contabilidad, conciliaciones ni usuarios
revoke all on table public.movimientos from rol_consulta;
revoke all on table public.registros_contables from rol_consulta;
revoke all on table public.conciliaciones from rol_consulta;
revoke all on table public.usuarios from rol_consulta;


--- 5. Crear usuarios con cada rol (CAMBIAR las contraseñas antes de usarlos en serio)
-- crear el usuario de administrador
create role admin_sofia with login password 'CambiaEstaClave#Admin1';
--- 6. asignar el rol rol_administrador
grant rol_administrador to admin_sofia;

-- crear el usuario de tesoreria
create role tesoreria_ana with login password 'CambiaEstaClave#Tes1';
--- 6. asignar el rol rol_tesoreria
grant rol_tesoreria to tesoreria_ana;

-- crear el usuario de inventarios
create role inventarios_luis with login password 'CambiaEstaClave#Inv1';
--- 6. asignar el rol rol_inventarios
grant rol_inventarios to inventarios_luis;

-- crear el usuario de contraloria
create role contraloria_pedro with login password 'CambiaEstaClave#Con1';
--- 6. asignar el rol rol_contraloria
grant rol_contraloria to contraloria_pedro;

-- crear el usuario de consulta
create role consulta_maria with login password 'CambiaEstaClave#Cns1';
--- 6. asignar el rol rol_consulta
grant rol_consulta to consulta_maria;
