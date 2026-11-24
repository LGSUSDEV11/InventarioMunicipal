# Sistema de Inventario de Bienes Patrimoniales - H. Ayuntamiento de Sahuayo

## Alumno: José de Jesús Flores Sánchez

## Descripción del Proyecto
Aplicación de escritorio desarrollada en Python para el control y conciliación del inventario de bienes patrimoniales del Ayuntamiento de Sahuayo. El sistema permite gestionar bienes, registrar movimientos, realizar conciliaciones físico-contables y generar reportes en PDF/Excel.

## Tecnologías Utilizadas
- **Lenguaje:** Python 3.12
- **Interfaz Gráfica:** CustomTkinter
- **Base de Datos:** PostgreSQL y SQLServer
- **Librerías principales:** `psycopg2` (conexión BD), `reportlab` (PDF), `openpyxl` (Excel), `python-dotenv` (variables de entorno).

*Nota sobre la interfaz:* Se eligió **CustomTkinter** en lugar de PyQt6 porque permitió replicar de manera más ágil y ligera el diseño institucional moderno (colores, tarjetas redondeadas, menú lateral) solicitado en las interfaces de referencia.

## Arquitectura y Estructura del Código
El proyecto sigue una arquitectura modular por componentes:
- `conexion/`: Clase encargada del manejo de la base de datos (commit, rollback, manejo de errores SQL).
- `componentes/`: Widgets reutilizables (sidebar, topbar, tablas, tarjetas, tema de colores).
- `vistas/`: Pantallas del sistema (Inicio, Bienes, Movimientos, Conciliación, Reportes, Usuarios, Configuración).
- `reportes/`: Lógica para generación de archivos PDF y Excel.
- `main.py`: Punto de entrada del sistema.

## Catálogos (Tablas Maestras)
Debido a que el dominio del sistema es el **inventario patrimonial municipal** (no un punto de venta), los catálogos que se administran en el sistema son: 
- Tipos de bien
- Áreas
- Edificios
- Cargos

*(No se incluyen Clientes o Proveedores porque no aplican a la naturaleza del Ayuntamiento).* Estos catálogos cuentan con su CRUD completo dentro del módulo de **Configuración**.

## Requisitos e Instalación

1. Tener instalado Python 3.9 o superior y PostgreSQL.
2. Clonar el repositorio o descomprimir el proyecto.
3. Crear un entorno virtual (opcional pero recomendado):
   ```bash
   python -m venv .venv
   .venv\Scripts\activate  # En Windows

## Inicio de sesión y usuarios (PostgreSQL + SQL Server)
- Antes de usar el login, ejecuta `sql/01_postgresql_usuarios.sql` en PostgreSQL y `sql/02_sqlserver_usuarios.sql` en SQL Server.
- Copia `.env.example` a `.env` y llena las variables `PG_*` y `MSSQL_*`.
- Las contraseñas se guardan con hash PBKDF2-SHA256. Las cuentas antiguas en texto plano se convierten a hash en su primer inicio de sesión exitoso.
- Registro, edición y baja de usuarios se escriben primero en PostgreSQL (fuente de verdad) y se replican en SQL Server por nombre de usuario. Si SQL Server no está disponible, se reintenta al abrir la app y en el siguiente login.
- Roles y permisos: ejecuta `sql/03_postgresql_roles_permisos.sql` y `sql/04_sqlserver_roles_permisos.sql`. Los roles, los permisos y qué permisos tiene cada rol se definen únicamente en esos scripts (tablas `roles`, `permisos`, `roles_permisos`, vista `v_permisos_usuario` y función `fn_tiene_permiso`). La app lee los permisos de PostgreSQL al iniciar sesión y solo los refleja: oculta módulos del menú y deshabilita botones. Para cambiar qué puede hacer un rol, edita la matriz del script y vuelve a ejecutarlo en ambas bases.
- Las cuentas creadas desde la pantalla de login tienen rol `Consulta` y estado `Activo` (se cambia en `servicios/usuarios_servicio.py`).
- Seguridad a nivel de base de datos (roles de PostgreSQL y SQL Server con GRANT/REVOKE/DENY, usuarios de prueba y verificación): `sql/05_postgresql_seguridad.sql` y `sql/06_sqlserver_seguridad.sql`. Usan la misma matriz de roles que los scripts 03 y 04.
