-- Usuarios de ejemplo para entrar a la APLICACIÓN (uno por rol). Ejecutar en PostgreSQL, base InventarioMunicipal.
-- Las contraseñas se guardan hasheadas (PBKDF2); la app copia estos usuarios a SQL Server al iniciar.
-- Requiere haber ejecutado 01 y 03 (columna password larga y tabla de roles).

insert into usuarios (usuario, password, rol, estado)
select 'admin', 'pbkdf2_sha256$600000$0bd02e92188864d41706f9481987d267$445e28803dad991b93945de568ec61e82fb6d2f6ee3f0c29f135d2a52c717399', 'Administrador', 'Activo'
where not exists (select 1 from usuarios where lower(usuario) = 'admin');

insert into usuarios (usuario, password, rol, estado)
select 'tesoreria', 'pbkdf2_sha256$600000$fc293c16307c25030f7316ccaa9b05be$420500251a534f4c1c85bb6821420c1ad8ac4253e5cc1ba2ed6ee6ac05b50a64', 'Tesoreria', 'Activo'
where not exists (select 1 from usuarios where lower(usuario) = 'tesoreria');

insert into usuarios (usuario, password, rol, estado)
select 'inventarios', 'pbkdf2_sha256$600000$6bb40d43e6fa088532962e12fc6eab5b$abf4c062b3fdfd162061e6b2ad7e8d4e86c0ad2ea51046c35b023ce0343db930', 'Inventarios', 'Activo'
where not exists (select 1 from usuarios where lower(usuario) = 'inventarios');

insert into usuarios (usuario, password, rol, estado)
select 'contraloria', 'pbkdf2_sha256$600000$8e6124cf9ba4b18348eb740b24167b09$8a5bc42bf9d49a192e438dff2b3a2b740a25f38d43c1199beb705f4c63a4957d', 'Contraloria', 'Activo'
where not exists (select 1 from usuarios where lower(usuario) = 'contraloria');

insert into usuarios (usuario, password, rol, estado)
select 'consulta', 'pbkdf2_sha256$600000$eaa5175a4845fc967298cc73ea9c864b$4d4a667da03315c6b8df28ea48a915e4f853516d9f50c1018546bde527fc79be', 'Consulta', 'Activo'
where not exists (select 1 from usuarios where lower(usuario) = 'consulta');

select usuario, rol, estado from usuarios order by id_usuario;
