"""Datos para una instancia de demostracion nueva. No cambia cuentas existentes."""
import json
import os

from sqlalchemy import select, text

from app.database import (
    seed_datos_base_demo,
    seed_experiencia_cliente_demo,
    seed_imagenes_demo,
    seed_planificaciones_demo,
    seed_recetas_demo,
    seed_restaurantes_menu_demo,
)
from app.database.conexion import SessionLocal
from app.database.crear_admin import ROLES_BASE, USUARIOS_DE_PRUEBA, sembrar_preferencias_iniciales
from app.models.rol import Rol
from app.models.usuario import Usuario


def sembrar():
    with SessionLocal.begin() as db:
        db.execute(text("SELECT pg_advisory_xact_lock(8013627)"))
        if db.scalar(select(Usuario.id_usuario).limit(1)) is not None:
            print("Instancia con usuarios. Se conserva el contenido.")
            return

        hashes = json.loads(os.environ["MENUOPT_DEMO_HASHES"])
        roles = {rol.nombre: rol for rol in db.scalars(select(Rol))}
        for nombre, descripcion in ROLES_BASE:
            if nombre not in roles:
                roles[nombre] = Rol(nombre=nombre, descripcion=descripcion, activo=True)
                db.add(roles[nombre])
        db.flush()
        for nombres, apellidos, correo, _, rol, telefono in USUARIOS_DE_PRUEBA:
            if not correo.endswith("@menuopt.com"):
                continue
            valor = hashes[correo]
            if len(valor) != 60 or not valor.startswith("$2b$"):
                raise ValueError("Se requieren hashes bcrypt para las cuentas de prueba.")
            db.add(Usuario(nombres=nombres, apellidos=apellidos, correo=correo,
                           contrasena_hash=valor, telefono=telefono,
                           estado="ACTIVO", id_rol=roles[rol].id_rol))
        sembrar_preferencias_iniciales(db, confirmar=False)
        print(seed_datos_base_demo.sembrar(db))
        for modulo in (seed_restaurantes_menu_demo, seed_recetas_demo,
                       seed_planificaciones_demo, seed_experiencia_cliente_demo,
                       seed_imagenes_demo):
            print(modulo.__name__, modulo.sembrar(db))
            db.flush()


if __name__ == "__main__":
    sembrar()
