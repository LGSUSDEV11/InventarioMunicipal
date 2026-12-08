import sys
from tkinter import Tk, messagebox

from conexion import ConexionPostgresql
from conexion import ConexionSqlServer
from componentes.permisos import Permisos
from servicios import ServicioUsuarios
from vistas.login import VentanaLogin
from vistas.ventana_principal import VentanaPrincipal


def main():
    # 1. PostgreSQL es obligatorio (fuente de verdad de usuarios e inventario)
    cnn_pg = ConexionPostgresql()
    if cnn_pg.crear_conexion() is None:
        raiz = Tk()
        raiz.withdraw()
        messagebox.showerror("Sin conexión",
                             "No se pudo conectar a PostgreSQL. Revisa tu archivo .env.")
        raiz.destroy()
        sys.exit(1)

    # 2. SQL Server es opcional al arrancar; si falla, la app abre y se sincroniza después
    cnn_sql = ConexionSqlServer()
    sql_ok = cnn_sql.crear_conexion() is not None

    # 3. Servicio de usuarios: escribe en PostgreSQL y replica en SQL Server
    servicio = ServicioUsuarios(cnn_pg, cnn_sql)
    if sql_ok:
        cambios, errores = servicio.sincronizar_todo()
        if cambios:
            print(f"Usuarios sincronizados hacia SQL Server: {cambios}")
        for e in errores:
            print(f"Error de sincronización: {e}")
    else:
        servicio.sync_pendiente = True
        print("No se pudo conectar a SQL Server; los usuarios se sincronizarán cuando esté disponible.")

    # 4. Login: la app principal solo se abre si las credenciales son válidas.
    #    Al pulsar "Cerrar sesión" se vuelve a mostrar el login; al cerrar la ventana se sale.
    try:
        while True:
            login = VentanaLogin(servicio, sql_server_ok=sql_ok)
            login.mainloop()
            sesion = login.usuario_autenticado
            if not sesion:
                break
            app = VentanaPrincipal(cnn_pg, cnn_sql, sesion["usuario"],
                                   Permisos(sesion["permisos"]), sesion["rol"])
            app.mainloop()
            if not app.cerro_sesion:
                break
    finally:
        cnn_pg.cerrar_conexion()
        if cnn_sql.CNX:
            cnn_sql.cerrar_conexion()


if __name__ == "__main__":
    main()
