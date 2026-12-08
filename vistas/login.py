import customtkinter as ctk
from componentes.tema import COLORES, FUENTES


class VentanaLogin(ctk.CTk):
    """Ventana de acceso con inicio de sesión y registro de cuentas.

    Al autenticarse guarda los datos en `self.usuario_autenticado` (dict con
    id_usuario, usuario y rol) y se cierra; main.py abre la ventana principal.
    """

    def __init__(self, servicio, sql_server_ok=True):
        super().__init__()
        self.servicio = servicio
        self.sql_server_ok = sql_server_ok
        self.usuario_autenticado = None

        self.title("Acceso — Sistema de Inventario Municipal")
        self.geometry("900x600")
        self.resizable(False, False)
        self.configure(fg_color=COLORES["fondo"])

        self._construir()
        self._mostrar_login()

    # ------------------------------------------------------------------ estructura
    def _construir(self):
        contenedor = ctk.CTkFrame(self, fg_color=COLORES["blanco"], corner_radius=16)
        contenedor.place(relx=0.5, rely=0.5, anchor="center", relwidth=0.8, relheight=0.84)

        izquierda = ctk.CTkFrame(contenedor, fg_color=COLORES["azul_oscuro"], corner_radius=16)
        izquierda.place(relx=0, rely=0, relwidth=0.45, relheight=1)

        ctk.CTkLabel(izquierda, text="SAHUAYO", font=("Segoe UI", 28, "bold"),
                     text_color=COLORES["blanco"]).pack(pady=(70, 0))
        ctk.CTkLabel(izquierda, text="GOBIERNO", font=("Segoe UI", 14),
                     text_color=COLORES["texto_sidebar"]).pack()
        ctk.CTkLabel(izquierda, text="TODOS PODEMOS", font=("Segoe UI", 12),
                     text_color=COLORES["texto_sidebar"]).pack(pady=(0, 40))
        ctk.CTkLabel(izquierda, text="Sistema de Inventario\nde Bienes Patrimoniales",
                     font=("Segoe UI", 16, "bold"),
                     text_color=COLORES["blanco"], justify="center").pack(pady=20)

        estado_sql = "conectado" if self.sql_server_ok else "sin conexión"
        ctk.CTkLabel(izquierda,
                     text=f"PostgreSQL: conectado\nSQL Server: {estado_sql}",
                     font=FUENTES["texto_peq"], text_color=COLORES["texto_sidebar"],
                     justify="center").pack(side="bottom", pady=20)

        self.derecha = ctk.CTkFrame(contenedor, fg_color=COLORES["blanco"], corner_radius=16)
        self.derecha.place(relx=0.45, rely=0, relwidth=0.55, relheight=1)

    def _limpiar_derecha(self):
        for w in self.derecha.winfo_children():
            w.destroy()

    def _entrada(self, placeholder, oculto=False):
        e = ctk.CTkEntry(self.derecha, placeholder_text=placeholder, width=320, height=42,
                         font=FUENTES["texto"], corner_radius=8,
                         border_color=COLORES["borde"], show="●" if oculto else "")
        e.pack(pady=6)
        return e

    def _boton(self, texto, comando):
        ctk.CTkButton(self.derecha, text=texto, width=320, height=44, font=FUENTES["boton"],
                      corner_radius=8, fg_color=COLORES["azul_boton"],
                      hover_color=COLORES["azul_boton_hover"], command=comando
                      ).pack(pady=(14, 6))

    def _enlace(self, texto, comando):
        ctk.CTkButton(self.derecha, text=texto, width=320, height=30, font=FUENTES["texto"],
                      fg_color="transparent", hover_color=COLORES["fondo"],
                      text_color=COLORES["azul_activo"], command=comando).pack()

    def _mensaje(self, texto, error=True):
        self.lbl_mensaje.configure(
            text=texto, text_color=COLORES["rojo"] if error else COLORES["verde"])

    def _crear_lbl_mensaje(self):
        self.lbl_mensaje = ctk.CTkLabel(self.derecha, text="", font=FUENTES["texto_peq"],
                                        wraplength=320, justify="center")
        self.lbl_mensaje.pack(pady=(4, 0))

    # ------------------------------------------------------------------ inicio de sesión
    def _mostrar_login(self, mensaje_ok=None, usuario=""):
        self._limpiar_derecha()
        ctk.CTkLabel(self.derecha, text="Iniciar sesión", font=FUENTES["titulo"],
                     text_color=COLORES["texto"]).pack(pady=(70, 5))
        ctk.CTkLabel(self.derecha, text="Ingrese sus credenciales para continuar",
                     font=FUENTES["texto"], text_color=COLORES["texto_claro"]).pack(pady=(0, 25))

        self.entry_usuario = self._entrada("Usuario")
        self.entry_password = self._entrada("Contraseña", oculto=True)
        if usuario:
            self.entry_usuario.insert(0, usuario)
        self._crear_lbl_mensaje()
        self._boton("Ingresar", self._ingresar)
        self._enlace("¿No tienes cuenta? Regístrate", self._mostrar_registro)

        self.entry_usuario.bind("<Return>", lambda _e: self.entry_password.focus())
        self.entry_password.bind("<Return>", lambda _e: self._ingresar())
        (self.entry_password if usuario else self.entry_usuario).focus()
        if mensaje_ok:
            self._mensaje(mensaje_ok, error=False)

    def _ingresar(self):
        res = self.servicio.autenticar(self.entry_usuario.get(), self.entry_password.get())
        if not res.ok:
            self.entry_password.delete(0, "end")
            self._mensaje(res.mensaje)
            return
        self.usuario_autenticado = res.datos
        self.destroy()

    # ------------------------------------------------------------------ registro
    def _mostrar_registro(self):
        self._limpiar_derecha()
        ctk.CTkLabel(self.derecha, text="Crear cuenta", font=FUENTES["titulo"],
                     text_color=COLORES["texto"]).pack(pady=(50, 5))
        ctk.CTkLabel(self.derecha, text="Completa los datos para registrarte",
                     font=FUENTES["texto"], text_color=COLORES["texto_claro"]).pack(pady=(0, 20))

        self.reg_usuario = self._entrada("Usuario (3-30 caracteres)")
        self.reg_password = self._entrada("Contraseña (mínimo 8 caracteres)", oculto=True)
        self.reg_confirmar = self._entrada("Confirmar contraseña", oculto=True)
        self._crear_lbl_mensaje()
        self._boton("Registrarme", self._registrar)
        self._enlace("← Volver a iniciar sesión", self._mostrar_login)

        self.reg_usuario.bind("<Return>", lambda _e: self.reg_password.focus())
        self.reg_password.bind("<Return>", lambda _e: self.reg_confirmar.focus())
        self.reg_confirmar.bind("<Return>", lambda _e: self._registrar())
        self.reg_usuario.focus()

    def _registrar(self):
        usuario = self.reg_usuario.get().strip()
        res = self.servicio.registrar_publico(usuario, self.reg_password.get(), self.reg_confirmar.get())
        if not res.ok:
            self._mensaje(res.mensaje)
            return
        aviso = res.mensaje if res.sync_ok else f"{res.mensaje} (SQL Server pendiente de sincronizar)."
        self._mostrar_login(mensaje_ok=f"{aviso} Ya puedes iniciar sesión.", usuario=usuario)
