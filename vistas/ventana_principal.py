import json
import customtkinter as ctk
from componentes.tema import COLORES
from componentes.sidebar import Sidebar
from componentes.topbar import Topbar
from vistas.inicio import VistaInicio
from componentes.permisos import Permisos
from servicios import ServicioUsuarios, Sesion


class VentanaPrincipal(ctk.CTk):

    def __init__(self, cnn_pg, cnn_sql, usuario, permisos=None, rol=""):
        super().__init__()
        self.cnn_pg = cnn_pg    # Conexión a PostgreSQL (Clever Cloud)
        self.cnn_sql = cnn_sql  # Conexión a SQL Server (Local)
        self.usuario = usuario
        self.cerro_sesion = False  # True cuando el usuario pulsa "Cerrar sesión" (main vuelve al login)
        self.rol = rol
        self.permisos = permisos or Permisos()  # sin permisos cargados se niega todo
        self.servicio_usuarios = ServicioUsuarios(cnn_pg, cnn_sql)
        self.sesion = Sesion(usuario, rol, frozenset(self.permisos.claves()))

        self.title("Sistema de Inventario de Bienes Patrimoniales — Sahuayo")
        self.geometry("1280x780")
        self.minsize(1100, 680)
        self.configure(fg_color=COLORES["fondo"])

        self._construir()
        permitidos = self.permisos.modulos_permitidos()
        self.mostrar(permitidos[0] if permitidos else "")
        if permitidos:
            self.sidebar.marcar_activo(permitidos[0])
        
        self.protocol("WM_DELETE_WINDOW", self._al_cerrar)
        
    def _al_cerrar(self):
        if self.cnn_pg:
            self.cnn_pg.cerrar_conexion()
        if self.cnn_sql and self.cnn_sql.CNX:
            self.cnn_sql.cerrar_conexion()
        self.destroy()


    def _cerrar_sesion(self):
        self.cerro_sesion = True
        self._al_cerrar()

    def _construir(self):
        self.sidebar = Sidebar(self, al_seleccionar=self.mostrar,
                           modulos_permitidos=self.permisos.modulos_permitidos())
        self.sidebar.pack(side="left", fill="y")

        contenedor_der = ctk.CTkFrame(self, fg_color=COLORES["fondo"], corner_radius=0)
        contenedor_der.pack(side="right", fill="both", expand=True)

        self.topbar = Topbar(contenedor_der, nombre_usuario=self.usuario, rol=self.rol,
                             al_cerrar_sesion=self._cerrar_sesion)
        self.topbar.pack(fill="x")

        self.area = ctk.CTkFrame(contenedor_der, fg_color=COLORES["fondo"], corner_radius=0)
        self.area.pack(fill="both", expand=True)

        from vistas.consulta_bienes import VistaConsultaBienes
        from vistas.alta_bienes import VistaAltaBienes
        from vistas.movimientos import VistaMovimientos
        from vistas.conciliacion import VistaConciliacion
        from vistas.reportes import VistaReportes
        from vistas.usuarios import VistaUsuarios
        from vistas.seguridad import VistaSeguridad
        from vistas.configuracion import VistaConfiguracion

        self.vistas = {
            "inicio": lambda: VistaInicio(self.area, self.cnn_pg, self.usuario),     
            "consulta": lambda: VistaConsultaBienes(self.area, self.cnn_pg, self.permisos),
            "alta": lambda: VistaAltaBienes(self.area, self.cnn_pg, cnn_sql=self.cnn_sql, usuario=self.usuario),
            "movimientos": lambda: VistaMovimientos(self.area, self.cnn_pg, self.permisos, cnn_sql=self.cnn_sql, usuario=self.usuario),
            "conciliacion": lambda: VistaConciliacion(self.area, self.cnn_pg, self.permisos),
            "reportes": lambda: VistaReportes(self.area, self.cnn_pg, self.permisos),
            "usuarios": lambda: VistaUsuarios(self.area, self.cnn_pg, self.servicio_usuarios, self.permisos, self.sesion),  
            "seguridad": lambda: VistaSeguridad(self.area, self.cnn_pg, self.permisos, self.usuario),
            "configuracion": lambda: VistaConfiguracion(self.area, self.cnn_pg, self.permisos),
        }

        pie = ctk.CTkLabel(
            contenedor_der,
            text="© 2025 H. Ayuntamiento de Sahuayo  |  Sistema de Inventario de Bienes Patrimoniales  |  Versión 1.0",
            font=("Segoe UI", 10), text_color=COLORES["texto_claro"]
        )
        pie.pack(fill="x", pady=6)

    def _refrescar_permisos(self):
        """Relee los permisos del usuario desde la base: un cambio hecho en la BD se respeta de inmediato."""
        try:
            resp = json.loads(self.cnn_pg.ejecutar_consulta(
                "SELECT clave FROM v_permisos_usuario WHERE LOWER(usuario) = LOWER(%s)", (self.usuario,)))
            if resp.get("estado"):
                self.permisos = Permisos([r["clave"] for r in resp["registros"]])
        except Exception:
            pass  # si falla la lectura se conservan los permisos del login

    def mostrar(self, clave):
        self._refrescar_permisos()
        for w in self.area.winfo_children():
            w.destroy()

        constructor = self.vistas.get(clave) if self.permisos.puede_ver_modulo(clave) else None
        if constructor:
            vista = constructor()
            vista.pack(fill="both", expand=True)
        else:
            ctk.CTkLabel(
                self.area,
                text="No tienes permiso para este módulo" if clave else "Tu rol no tiene módulos asignados",
                font=("Segoe UI", 18), text_color=COLORES["texto_claro"]
            ).pack(expand=True)