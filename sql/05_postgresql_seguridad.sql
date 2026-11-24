--- ==========================================================================================================================================
--      TEMA: USUARIOS, ROLES, PERMISOS (SEGURIDAD A NIVEL DE BASE DE DATOS)
--      SISTEMA: CONTROL DE BIENES MUNICIPALES - SAHUAYO
--      MOTOR: POSTGRESQL                BASE DE DATOS: "InventarioMunicipal"
--      FECHA: 24 DE NOVIEMBRE DEL 2026
--      AUTOR: ______________________________
--- ==========================================================================================================================================
-- Ejecutar UNA VEZ con un superusuario (postgres) conectado a "InventarioMunicipal" y con las tablas ya creadas.
-- Tablas del sistema: usuarios, cargos, responsables, areas, edificios, ubicaciones, tipos_bien, bienes,
--                     registros_contables, conciliaciones, movimientos
-- Misma matriz de roles que sql/03_postgresql_roles_permisos.sql (esa define lo que ve la app; esta lo que permite la base).


-- 1. Quitar los permisos a PUBLIC (nadie entra a la base ni al esquema si no se le otorga expresamente)
revoke all on database "InventarioMunicipal" from public;
revoke all on schema public from public;

-- La cuenta de la aplicacion (app_inventario) no debe perder acceso al quitar PUBLIC:
do $$
begin
    if exists (select 1 from pg_roles where rolname = 'app_inventario') then
        execute 'grant connect on database "InventarioMunicipal" to app_inventario';
        execute 'grant usage on schema public to app_inventario';
        execute 'grant all privileges on all tables in schema public to app_inventario';
        execute 'grant all privileges on all sequences in schema public to app_inventario';
    end if;
end $$;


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

--- crear el rol_administrador
create role rol_administrador NOLOGIN;

-- crear el rol_tesoreria, rol_inventarios, rol_contraloria, rol_consulta
create role rol_tesoreria NOLOGIN;
create role rol_inventarios NOLOGIN;
create role rol_contraloria NOLOGIN;
create role rol_consulta NOLOGIN;


--- 3. Otorgar los permisos a los roles

-- Permiso para conectarse a la base de datos y usar el esquema (todos los roles)
grant connect on database "InventarioMunicipal" to rol_administrador, rol_tesoreria, rol_inventarios, rol_contraloria, rol_consulta;
grant usage on schema public to rol_administrador, rol_tesoreria, rol_inventarios, rol_contraloria, rol_consulta;


-- Asignar permisos del ROL_ADMINISTRADOR
grant all privileges on database "InventarioMunicipal" to rol_administrador;
grant all privileges on schema public to rol_administrador;
grant all privileges on all tables in schema public to rol_administrador;
grant all privileges on all sequences in schema public to rol_administrador;
-- tablas que se creen despues tambien quedan para el administrador
alter default privileges in schema public grant all privileges on tables to rol_administrador;
alter default privileges in schema public grant all privileges on sequences to rol_administrador;


/*
ESQUEMA DE PERMISOS ROL_TESORERIA
Esquema   Tabla                  Permisos
public    bienes                 Consultar, insertar y actualizar
public    movimientos            Consultar e insertar
public    registros_contables    Consultar, insertar y actualizar
public    conciliaciones         Consultar, insertar y actualizar
public    tipos_bien, areas, edificios, ubicaciones, responsables, cargos    Consultar
public    usuarios               Consultar solo id_usuario y usuario (para mostrar quien registro cada operacion)
*/

-- catalogos de solo lectura
grant select on public.tipos_bien, public.areas, public.edificios, public.ubicaciones,
                public.responsables, public.cargos to rol_tesoreria;
-- bienes y movimientos
grant select, insert, update on public.bienes to rol_tesoreria;
grant select, insert on public.movimientos to rol_tesoreria;
-- contabilidad y conciliacion
grant select, insert, update on public.registros_contables, public.conciliaciones to rol_tesoreria;
-- usuarios: sin acceso a la columna password
grant select (id_usuario, usuario) on public.usuarios to rol_tesoreria;
-- las columnas serial necesitan permiso sobre su secuencia para poder insertar
grant usage, select on all sequences in schema public to rol_tesoreria;

/*
Restricciones:
*/

-- no puede eliminar bienes, movimientos, registros contables ni conciliaciones
revoke delete on table public.bienes, public.movimientos, public.registros_contables, public.conciliaciones from rol_tesoreria;

-- no puede modificar ni borrar el historial de movimientos
revoke update, delete on table public.movimientos from rol_tesoreria;

-- no puede administrar catalogos
revoke insert, update, delete on table public.tipos_bien, public.areas, public.edificios, public.ubicaciones,
                                       public.responsables, public.cargos from rol_tesoreria;

-- no puede administrar usuarios ni ver contrasenas
revoke insert, update, delete on table public.usuarios from rol_tesoreria;
revoke select (password) on table public.usuarios from rol_tesoreria;


/*
ESQUEMA DE PERMISOS ROL_INVENTARIOS
Esquema   Tabla                  Permisos
public    bienes                 Consultar, insertar y actualizar
public    movimientos            Consultar e insertar
public    tipos_bien, areas, edificios, ubicaciones, responsables, cargos    Consultar
public    usuarios               Consultar solo id_usuario y usuario
public    registros_contables, conciliaciones                                Sin acceso
*/

grant select on public.tipos_bien, public.areas, public.edificios, public.ubicaciones,
                public.responsables, public.cargos to rol_inventarios;
grant select, insert, update on public.bienes to rol_inventarios;
grant select, insert on public.movimientos to rol_inventarios;
grant select (id_usuario, usuario) on public.usuarios to rol_inventarios;
grant usage, select on all sequences in schema public to rol_inventarios;

/*
Restricciones:
*/

-- no puede eliminar bienes ni movimientos
revoke delete on table public.bienes, public.movimientos from rol_inventarios;

-- no puede modificar ni borrar el historial de movimientos
revoke update, delete on table public.movimientos from rol_inventarios;

-- no puede ver ni modificar la informacion contable ni las conciliaciones
revoke all on table public.registros_contables, public.conciliaciones from rol_inventarios;

-- no puede administrar catalogos
revoke insert, update, delete on table public.tipos_bien, public.areas, public.edificios, public.ubicaciones,
                                       public.responsables, public.cargos from rol_inventarios;

-- no puede administrar usuarios ni ver contrasenas
revoke insert, update, delete on table public.usuarios from rol_inventarios;
revoke select (password) on table public.usuarios from rol_inventarios;


/*
ESQUEMA DE PERMISOS ROL_CONTRALORIA
Esquema   Tabla                  Permisos
public    bienes, movimientos, registros_contables, conciliaciones       Consultar
public    tipos_bien, areas, edificios, ubicaciones, responsables, cargos Consultar
public    usuarios               Consultar solo id_usuario y usuario
*/

grant select on public.bienes, public.movimientos, public.registros_contables, public.conciliaciones,
                public.tipos_bien, public.areas, public.edificios, public.ubicaciones,
                public.responsables, public.cargos to rol_contraloria;
grant select (id_usuario, usuario) on public.usuarios to rol_contraloria;

/*
Restricciones:
*/

-- solo lectura: no inserta, no actualiza y no elimina en ninguna tabla
revoke insert, update, delete on all tables in schema public from rol_contraloria;

-- no ve contrasenas
revoke select (password) on table public.usuarios from rol_contraloria;


/*
ESQUEMA DE PERMISOS ROL_CONSULTA
Esquema   Tabla                  Permisos
public    bienes, tipos_bien, areas, edificios, ubicaciones, responsables, cargos    Consultar
*/

grant select on public.bienes, public.tipos_bien, public.areas, public.edificios,
                public.ubicaciones, public.responsables, public.cargos to rol_consulta;

/*
Restricciones:
*/

-- solo lectura
revoke insert, update, delete on all tables in schema public from rol_consulta;

-- no ve movimientos, contabilidad, conciliaciones ni usuarios
revoke all on table public.movimientos, public.registros_contables, public.conciliaciones, public.usuarios from rol_consulta;


--- 4. Crear usuarios de prueba, uno por rol (CAMBIAR las contrasenas antes de usarlos en serio)
create role admin_prueba with login password 'CambiaEstaClave#Admin1';
create role tesoreria_prueba with login password 'CambiaEstaClave#Tesoreria1';
create role inventarios_prueba with login password 'CambiaEstaClave#Inventarios1';
create role contraloria_prueba with login password 'CambiaEstaClave#Contraloria1';
create role consulta_prueba with login password 'CambiaEstaClave#Consulta1';

--- 5. asignar el rol a cada usuario
grant rol_administrador to admin_prueba;
grant rol_tesoreria to tesoreria_prueba;
grant rol_inventarios to inventarios_prueba;
grant rol_contraloria to contraloria_prueba;
grant rol_consulta to consulta_prueba;


---- VERIFICAR LOS PERMISOS (como superusuario se puede cambiar de rol para probar)
-- resumen de permisos de tabla por rol
select grantee, table_name, string_agg(privilege_type, ', ' order by privilege_type) as permisos
from information_schema.role_table_grants
where grantee like 'rol\_%'
group by grantee, table_name
order by grantee, table_name;

-- TESORERIA
set role tesoreria_prueba;
select * from bienes;                                       -- debe funcionar
select id_usuario, usuario from usuarios;                   -- debe funcionar
select * from usuarios;                                     -- debe FALLAR: no ve la columna password
delete from bienes where id_bien = 1;                       -- debe FALLAR: permission denied
reset role;

-- CONTRALORIA
set role contraloria_prueba;
select * from conciliaciones;                               -- debe funcionar
update bienes set estado = estado where id_bien = 1;        -- debe FALLAR: es solo lectura
reset role;

-- CONSULTA
set role consulta_prueba;
select * from bienes;                                       -- debe funcionar
select * from movimientos;                                  -- debe FALLAR: sin acceso
reset role;


--- 6. LIMPIEZA (solo si necesitas deshacer las pruebas; ejecutar como superusuario)
/*
drop owned by admin_prueba, tesoreria_prueba, inventarios_prueba, contraloria_prueba, consulta_prueba;
drop role admin_prueba, tesoreria_prueba, inventarios_prueba, contraloria_prueba, consulta_prueba;
drop owned by rol_administrador, rol_tesoreria, rol_inventarios, rol_contraloria, rol_consulta;
drop role rol_administrador, rol_tesoreria, rol_inventarios, rol_contraloria, rol_consulta;
*/
