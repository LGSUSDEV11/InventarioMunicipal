import json
from tkinter import messagebox
import customtkinter as ctk
from componentes.tema import COLORES, FUENTES
from componentes.permisos import Permisos


class VistaSeguridad(ctk.CTkFrame):
    """Muestra roles, usuarios y la matriz de permisos leídos de la base de datos.

    Cada casilla de la matriz llama al procedimiento sp_asignar_permiso. El botón Actualizar
    vuelve a leer la base, así se ven los cambios hechos desde pgAdmin.
    """

    def __init__(self, master, cnn, permisos=None, usuario=None):
        super().__init__(master, fg_color=COLORES["fondo"], corner_radius=0)
        self.cnn = cnn
        self.permisos = permisos or Permisos()
        self.usuario = usuario
        self.puede_editar = self.permisos.tiene("usuarios.editar")
        self._construir()
        self._cargar()

    # ------------------------------------------------------------------ datos
    def _traer(self, sql, params=None):
        resp = json.loads(self.cnn.ejecutar_consulta(sql, params))
        return resp["registros"] if resp.get("estado") else []

    def _cargar(self):
        self.roles = self._traer("SELECT id_rol, nombre, descripcion FROM roles ORDER BY id_rol")
        self.perms = self._traer("SELECT id_permiso, clave, modulo, descripcion FROM permisos ORDER BY modulo, clave")
        asignados = self._traer("SELECT r.nombre AS rol, p.clave FROM roles_permisos rp "
                                "JOIN roles r ON r.id_rol = rp.id_rol JOIN permisos p ON p.id_permiso = rp.id_permiso")
        self.asignados = {(a["rol"], a["clave"]) for a in asignados}
        self.usuarios = self._traer("SELECT usuario, rol, estado FROM usuarios ORDER BY usuario")
        self._dibujar()

    # ------------------------------------------------------------------ interfaz
    def _construir(self):
        encabezado = ctk.CTkFrame(self, fg_color="transparent")
        encabezado.pack(fill="x", padx=30, pady=(25, 0))
        ctk.CTkLabel(encabezado, text="🛡️  Roles y permisos", font=FUENTES["titulo"],
                     text_color=COLORES["texto"]).pack(side="left")
        ctk.CTkButton(encabezado, text="🔄  Actualizar", width=120, height=36, font=FUENTES["boton"],
                      fg_color=COLORES["azul_boton"], hover_color=COLORES["azul_boton_hover"],
                      command=self._cargar).pack(side="right")
        ctk.CTkLabel(self, text="Datos leídos de PostgreSQL. Las casillas modifican roles_permisos "
                                "mediante el procedimiento sp_asignar_permiso.",
                     font=FUENTES["texto"], text_color=COLORES["texto_claro"]).pack(
            anchor="w", padx=30, pady=(0, 15))

        self.tabs = ctk.CTkTabview(
            self, fg_color=COLORES["blanco"],
            segmented_button_selected_color=COLORES["azul_boton"],
            segmented_button_selected_hover_color=COLORES["azul_boton_hover"],
            segmented_button_unselected_color=COLORES["blanco"],
            segmented_button_unselected_hover_color=COLORES["fondo"],
            text_color=COLORES["texto"])
        self.tabs.pack(fill="both", expand=True, padx=30, pady=(0, 20))
        for nombre in ("Usuarios", "Roles", "Matriz de permisos"):
            self.tabs.add(nombre)

    def _limpiar(self, tab):
        for w in self.tabs.tab(tab).winfo_children():
            w.destroy()
        marco = ctk.CTkScrollableFrame(self.tabs.tab(tab), fg_color=COLORES["blanco"])
        marco.pack(fill="both", expand=True)
        return marco

    def _celda(self, marco, texto, fila, col, negrita=False, ancho=None):
        ctk.CTkLabel(marco, text=texto, anchor="center", width=ancho or 0,
                     font=("Segoe UI", 11, "bold") if negrita else FUENTES["texto_peq"],
                     text_color=COLORES["azul_oscuro"] if negrita else COLORES["texto"]).grid(
            row=fila, column=col, sticky="ew", padx=10, pady=6)

    def _dibujar(self):
        # --- Usuarios
        marco = self._limpiar("Usuarios")
        for c, t in enumerate(("Usuario", "Rol", "Estado", "Permisos")):
            self._celda(marco, t, 0, c, True)
        for i, u in enumerate(self.usuarios, start=1):
            total = sum(1 for (r, _) in self.asignados if r == u["rol"])
            for c, v in enumerate((u["usuario"], u["rol"], u["estado"], total)):
                self._celda(marco, v, i, c)

        # --- Roles
        marco = self._limpiar("Roles")
        for c, t in enumerate(("Rol", "Descripción", "Permisos", "Usuarios")):
            self._celda(marco, t, 0, c, True)
        for i, r in enumerate(self.roles, start=1):
            n_perm = sum(1 for (rol, _) in self.asignados if rol == r["nombre"])
            n_usr = sum(1 for u in self.usuarios if u["rol"] == r["nombre"])
            for c, v in enumerate((r["nombre"], r["descripcion"], n_perm, n_usr)):
                self._celda(marco, v, i, c)

        # --- Matriz permisos x roles
        marco = self._limpiar("Matriz de permisos")
        self._celda(marco, "Permiso", 0, 0, True, 230)
        for c, r in enumerate(self.roles, start=1):
            self._celda(marco, r["nombre"], 0, c, True)
        self.casillas = {}
        for i, p in enumerate(self.perms, start=1):
            self._celda(marco, p["clave"], i, 0)
            for c, r in enumerate(self.roles, start=1):
                var = ctk.BooleanVar(value=(r["nombre"], p["clave"]) in self.asignados)
                cb = ctk.CTkCheckBox(marco, text="", width=24, variable=var,
                                     state="normal" if self.puede_editar else "disabled",
                                     command=lambda rn=r["nombre"], cl=p["clave"], v=var: self._cambiar(rn, cl, v))
                cb.grid(row=i, column=c, padx=10, pady=4)

    # ------------------------------------------------------------------ cambios
    def _cambiar(self, rol, clave, var):
        otorgar = bool(var.get())
        resp = json.loads(self.cnn.ejecutar_consulta(
            "CALL sp_asignar_permiso(%s, %s, %s, %s)", (self.usuario, rol, clave, otorgar)))
        if resp.get("estado"):
            if otorgar:
                self.asignados.add((rol, clave))
            else:
                self.asignados.discard((rol, clave))
            return
        var.set(not otorgar)  # el procedimiento rechazó el cambio: se regresa la casilla
        error = (resp.get("error") or "No se pudo modificar el permiso.").splitlines()[0]
        messagebox.showerror("No se pudo cambiar el permiso", error)
