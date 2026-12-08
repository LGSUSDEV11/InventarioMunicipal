class RepoUsuarios:
    # PostgreSQL (%s)
    PG_BUSCAR = "SELECT id_usuario, usuario, rol, estado FROM usuarios WHERE 1=1"
    PG_INSERTAR = "INSERT INTO usuarios (usuario, password, rol, estado) VALUES (%s, %s, %s, %s)"
    PG_ACTUALIZAR_CON_PASS = "UPDATE usuarios SET password = %s, rol = %s, estado = %s WHERE id_usuario = %s"
    PG_ACTUALIZAR_SIN_PASS = "UPDATE usuarios SET rol = %s, estado = %s WHERE id_usuario = %s"
    PG_ELIMINAR = "DELETE FROM usuarios WHERE id_usuario = %s"

    # SQL Server (?)
    SQL_BUSCAR = "SELECT id_usuario, usuario, rol, estado FROM usuarios WHERE 1=1"
    SQL_INSERTAR = "INSERT INTO usuarios (usuario, password, rol, estado) VALUES (?, ?, ?, ?)"
    SQL_ACTUALIZAR_CON_PASS = "UPDATE usuarios SET password = ?, rol = ?, estado = ? WHERE id_usuario = ?"
    SQL_ACTUALIZAR_SIN_PASS = "UPDATE usuarios SET rol = ?, estado = ? WHERE id_usuario = ?"
    SQL_ELIMINAR = "DELETE FROM usuarios WHERE id_usuario = ?"
    
    # --- Autenticación y sincronización (incluyen la columna password) ---
    PG_POR_USUARIO = ("SELECT id_usuario, usuario, password, rol, estado "
                      "FROM usuarios WHERE LOWER(usuario) = LOWER(%s)")
    PG_TODOS_CON_PASS = "SELECT id_usuario, usuario, password, rol, estado FROM usuarios"
    # Bajas pendientes de replicar a SQL Server (tabla creada en sql/01_postgresql_usuarios.sql)
    PG_BAJA_REGISTRAR = "INSERT INTO bajas_pendientes (usuario) VALUES (%s)"
    PG_BAJA_ULTIMA = "SELECT MAX(id) AS id FROM bajas_pendientes WHERE usuario = %s AND replicado = FALSE"
    PG_BAJAS_PENDIENTES = "SELECT id, usuario FROM bajas_pendientes WHERE replicado = FALSE ORDER BY id"
    PG_BAJA_MARCAR = "UPDATE bajas_pendientes SET replicado = TRUE, fecha_replicado = NOW() WHERE id = %s"

    # Revalidación de permisos en la base (cubre cambios de rol y cuentas desactivadas)
    PG_TIENE_PERMISO = "SELECT fn_tiene_permiso(%s, %s) AS permitido"

    PG_PERMISOS ="SELECT clave FROM v_permisos_usuario WHERE id_usuario = %s"
    PG_ACTUALIZAR_PASS = "UPDATE usuarios SET password = %s WHERE id_usuario = %s"

    SQL_TODOS_CON_PASS = "SELECT usuario, password, rol, estado FROM usuarios"
    SQL_ACTUALIZAR_POR_USUARIO = "UPDATE usuarios SET password = ?, rol = ?, estado = ? WHERE usuario = ?"
    SQL_ELIMINAR_POR_USUARIO = "DELETE FROM usuarios WHERE usuario = ?"

    # Estadísticas
    PG_STATS = """
        SELECT COUNT(*) AS total,
               COUNT(*) FILTER (WHERE estado='Activo') AS activos,
               COUNT(*) FILTER (WHERE estado='Inactivo') AS inactivos
        FROM usuarios
    """
    SQL_STATS = """
        SELECT COUNT(*) AS total,
               SUM(CASE WHEN estado='Activo' THEN 1 ELSE 0 END) AS activos,
               SUM(CASE WHEN estado='Inactivo' THEN 1 ELSE 0 END) AS inactivos
        FROM usuarios
    """