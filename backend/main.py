from fastapi import FastAPI, Depends, HTTPException, status, File, UploadFile, Form
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import OAuth2PasswordBearer, OAuth2PasswordRequestForm
from fastapi.staticfiles import StaticFiles
from fastapi.responses import FileResponse
from pydantic import BaseModel
from sqlalchemy import create_engine, Column, Integer, String, ForeignKey, Numeric, DateTime, Date, Boolean, func
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import declarative_base, sessionmaker, Session
from typing import List, Optional
from passlib.context import CryptContext
from datetime import datetime, timedelta, timezone
from decimal import Decimal
from contextlib import asynccontextmanager
from jose import JWTError, jwt
import shutil, os, re

# ============================================
# 1. CONFIGURACIÓN
# ============================================
import os
from dotenv import load_dotenv

load_dotenv()

# 1. Obtener la URL y limpiar espacios o saltos de línea
SQLALCHEMY_DATABASE_URL = os.getenv("DATABASE_URL", "").strip()

# 2. Normalizar el esquema para SQLAlchemy 2.x
if SQLALCHEMY_DATABASE_URL.startswith("postgres://"):
    SQLALCHEMY_DATABASE_URL = "postgresql://" + SQLALCHEMY_DATABASE_URL[len("postgres://"):]

# 3. Especificar el driver psycopg2 explícitamente para evitar conflictos con SQLAlchemy 2.1
if SQLALCHEMY_DATABASE_URL.startswith("postgresql://") and "+" not in SQLALCHEMY_DATABASE_URL.split("://")[0]:
    SQLALCHEMY_DATABASE_URL = "postgresql+psycopg2://" + SQLALCHEMY_DATABASE_URL[len("postgresql://"):]

# 4. Crear el engine (esto es la línea 28, ya con la URL corregida)
engine = create_engine(SQLALCHEMY_DATABASE_URL, pool_pre_ping=True)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()

SECRET_KEY = os.getenv("SECRET_KEY", "super_secreto_gas_trazabilidad_CAMBIAR_EN_PROD")
ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = 480

MAX_UPLOAD_BYTES = 5 * 1024 * 1024  # 5MB
BOGOTA_OFFSET = timezone(timedelta(hours=-5))  # Colombia sin DST

pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")
oauth2_scheme = OAuth2PasswordBearer(tokenUrl="api/v1/login")

# ============================================
# 2. MODELOS
# ============================================
class UbicacionDB(Base):
    __tablename__ = "ubicaciones"
    id = Column(Integer, primary_key=True, index=True)
    codigo = Column(String, unique=True, index=True)
    nombre = Column(String)
    tipo = Column(String)
    responsable = Column(String, nullable=True)

class TipoPipetaDB(Base):
    __tablename__ = "tipos_pipeta"
    id = Column(Integer, primary_key=True, index=True)
    codigo = Column(String, unique=True, index=True)
    nombre = Column(String)

class InventarioDB(Base):
    __tablename__ = "inventario"
    id = Column(Integer, primary_key=True, index=True)
    ubicacion_id = Column(Integer, ForeignKey("ubicaciones.id"))
    tipo_pipeta_id = Column(Integer, ForeignKey("tipos_pipeta.id"))
    cantidad_llenos = Column(Integer, default=0)
    cantidad_vacios = Column(Integer, default=0)

class ClienteDB(Base):
    __tablename__ = "clientes"
    id = Column(Integer, primary_key=True, index=True)
    nombre = Column(String, index=True)
    telefono = Column(String, nullable=True)
    direccion = Column(String, nullable=True)
    barrio = Column(String, nullable=True)
    saldo_cartera = Column(Numeric(10, 2), default=0.0)
    es_distribuidor = Column(Boolean, default=False) # <-- NUEVO
    observaciones = Column(String, nullable=True)

class ProgramacionRutaDB(Base):
    __tablename__ = "programacion_rutas"
    id = Column(Integer, primary_key=True, index=True)
    distribuidor_id = Column(Integer, ForeignKey("clientes.id"))
    tipo_pipeta_id = Column(Integer, ForeignKey("tipos_pipeta.id"))
    cantidad = Column(Integer)
    fecha_carga = Column(Date)
    estado = Column(String, default="PENDIENTE")
    precio_unitario = Column(Numeric(10, 2), default=0)
    tipo_pago = Column(String, default="EFECTIVO")
    fecha_creacion = Column(DateTime, default=datetime.utcnow)


class PrecioCategoriaDB(Base):
    __tablename__ = "precios_categoria"
    id = Column(Integer, primary_key=True, index=True)
    categoria = Column(String, unique=True, nullable=False)
    precio_base = Column(Numeric(10, 2), default=0)
    margen_distribuidor_porc = Column(Numeric(5, 2), default=0)
    margen_distribuidor_fijo = Column(Numeric(10, 2), default=0)
    margen_cliente_porc = Column(Numeric(5, 2), default=0)
    margen_cliente_fijo = Column(Numeric(10, 2), default=0)
    margen_ruta_porc = Column(Numeric(5, 2), default=0)
    margen_ruta_fijo = Column(Numeric(10, 2), default=0)
    vigente_desde = Column(Date, default=datetime.utcnow)
    vigente_hasta = Column(Date, nullable=True)
    activo = Column(Boolean, default=True)
    notas = Column(String, nullable=True)
    fecha_creacion = Column(DateTime, default=datetime.utcnow)


class UsuarioDB(Base):
    __tablename__ = "usuarios"
    id = Column(Integer, primary_key=True, index=True)
    username = Column(String, unique=True, index=True)
    hashed_password = Column(String)
    rol = Column(String)
    ubicacion_id = Column(Integer, ForeignKey("ubicaciones.id"), nullable=True)
    estado = Column(String, default="DISPONIBLE")
    telefono = Column(String, nullable=True)
    direccion = Column(String, nullable=True)
    notas = Column(String, nullable=True)


class PrecioPipetaDB(Base):
    __tablename__ = "precios_pipeta"
    id = Column(Integer, primary_key=True, index=True)
    tipo_pipeta_id = Column(Integer, ForeignKey("tipos_pipeta.id"))
    precio_base = Column(Numeric(10, 2), default=0)
    margen_distribuidor_porc = Column(Numeric(5, 2), default=0)
    margen_distribuidor_fijo = Column(Numeric(10, 2), default=0)
    margen_cliente_porc = Column(Numeric(5, 2), default=0)
    margen_cliente_fijo = Column(Numeric(10, 2), default=0)
    margen_ruta_porc = Column(Numeric(5, 2), default=0)
    margen_ruta_fijo = Column(Numeric(10, 2), default=0)
    vigente_desde = Column(Date, default=datetime.utcnow)
    vigente_hasta = Column(Date, nullable=True)
    activo = Column(Boolean, default=True)
    notas = Column(String, nullable=True)
    fecha_creacion = Column(DateTime, default=datetime.utcnow)



class VentaDB(Base):
    __tablename__ = "ventas"
    id = Column(Integer, primary_key=True, index=True)
    cliente_id = Column(Integer, ForeignKey("clientes.id"), nullable=True)
    usuario_id = Column(Integer, ForeignKey("usuarios.id"))
    ubicacion_id = Column(Integer, ForeignKey("ubicaciones.id"), nullable=True) 
    tipo_pipeta_id = Column(Integer, ForeignKey("tipos_pipeta.id"))
    tipo_pipeta_recibe_id = Column(Integer, ForeignKey("tipos_pipeta.id"), nullable=True)
    cantidad = Column(Integer)
    cantidad_recibe = Column(Integer, default=0)
    precio_unitario = Column(Numeric(10, 2))
    total = Column(Numeric(10, 2))
    tipo_pago = Column(String)
    foto_comprobante = Column(String, nullable=True)
    foto_entrega = Column(String, nullable=True)
    es_venta_cilindro = Column(Boolean, default=False)
    mensajero_id = Column(Integer, ForeignKey("usuarios.id"), nullable=True) 
    fecha = Column(DateTime, default=datetime.utcnow)
    fecha_entrega = Column(DateTime, nullable=True)
    estado_entrega = Column(String, default="PENDIENTE")
    foto_novedad = Column(String, nullable=True)
    hora_programada = Column(DateTime, nullable=True) 
    motivo_anulacion = Column(String, nullable=True)
    precio_cilindro = Column(Numeric(10, 2), default=0)
    observacion_pedido = Column(String, nullable=True)
    es_venta_mayorista = Column(Boolean, default=False)
    precio_manual = Column(Boolean, default=False)
    monto_credito = Column(Numeric(10, 2), default=0)
    es_venta_ruta = Column(Boolean, default=False) # <-- NUEVA LÍNEA
    recibio_vacio_ruta = Column(Boolean, default=False)

class GastoDB(Base):
    __tablename__ = "gastos"
    __allow_unmapped__ = True
    id = Column(Integer, primary_key=True, index=True)
    descripcion = Column(String)
    monto = Column(Numeric(10, 2))
    fecha = Column(DateTime, default=datetime.utcnow)
    usuario_id = Column(Integer, ForeignKey("usuarios.id"))
    ubicacion_id = Column(Integer, ForeignKey("ubicaciones.id"), nullable=True)
    mensajero_id = Column(Integer, ForeignKey("usuarios.id"), nullable=True)
    foto_recibo = Column(String, nullable=True) # <--- NUEVA
    aprobado = Column(Boolean, default=False) # <-- NUEVO
    viatico_id = Column(Integer, ForeignKey("viaticos.id"), nullable=True)
    origen = Column(String, default="PERSONAL")       # PERSONAL o EMPRESA
    categoria = Column(String, default="OTROS")        # Solo para EMPRESA
    metodo_pago = Column(String, default="EFECTIVO")   # EFECTIVO, TRANSFERENCIA

class ViaticoDB(Base):
    __tablename__ = "viaticos"
    id = Column(Integer, primary_key=True, index=True)
    usuario_id = Column(Integer, ForeignKey("usuarios.id"), nullable=False)
    monto_entregado = Column(Numeric(12, 2), nullable=False)
    fecha = Column(DateTime, default=datetime.utcnow)
    observacion = Column(String, nullable=True)
    estado = Column(String, default="ACTIVO")  # ACTIVO, LIQUIDADO
    fecha_liquidacion = Column(DateTime, nullable=True)



class RecogidaDB(Base):
    __tablename__ = "recogidas"
    id = Column(Integer, primary_key=True, index=True)
    mensajero_id = Column(Integer, ForeignKey("usuarios.id"))
    admin_id = Column(Integer, ForeignKey("usuarios.id"), nullable=True)
    monto = Column(Numeric(10, 2))
    estado = Column(String, default="PENDIENTE") # PENDIENTE, CONFIRMADA
    fecha_creacion = Column(DateTime, default=datetime.utcnow)
    fecha_confirmacion = Column(DateTime, nullable=True)


class MovimientoInventarioDB(Base):
    __tablename__ = "movimientos_inventario"
    id = Column(Integer, primary_key=True, index=True)
    ubicacion_id = Column(Integer, ForeignKey("ubicaciones.id"), index=True)
    tipo_pipeta_id = Column(Integer, ForeignKey("tipos_pipeta.id"), index=True)
    delta_llenos = Column(Integer, default=0)
    delta_vacios = Column(Integer, default=0)
    tipo = Column(String)  # VENTA, TRASLADO_ORIGEN, TRASLADO_DESTINO, AJUSTE, NOVEDAD, REASIGNACION, ANULACION
    referencia_id = Column(Integer, nullable=True)
    usuario_id = Column(Integer, ForeignKey("usuarios.id"))
    fecha = Column(DateTime, default=datetime.utcnow, index=True)

class CuadreCamionDB(Base):
    __tablename__ = "cuadres_camion"
    id = Column(Integer, primary_key=True, index=True)
    fecha = Column(Date, nullable=False)
    carro_id = Column(Integer, ForeignKey("ubicaciones.id"))
    tipo_pipeta_id = Column(Integer, ForeignKey("tipos_pipeta.id"))
    salio = Column(Integer, default=0)
    vendio_ruta = Column(Integer, default=0)
    entrego_mayorista = Column(Integer, default=0)
    esperado_llenos = Column(Integer, default=0)
    real_llenos = Column(Integer, default=0)
    esperado_vacios = Column(Integer, default=0)
    real_vacios = Column(Integer, default=0)
    diferencia_llenos = Column(Integer, default=0)
    diferencia_vacios = Column(Integer, default=0)
    observacion = Column(String, nullable=True)
    usuario_id = Column(Integer, ForeignKey("usuarios.id"))
    fecha_creacion = Column(DateTime, default=datetime.utcnow)

class AbonoClienteDB(Base):
    __tablename__ = "abonos_clientes"
    id = Column(Integer, primary_key=True, index=True)
    cliente_id = Column(Integer, ForeignKey("clientes.id"))
    monto = Column(Numeric(10, 2), nullable=False)
    metodo_pago = Column(String, default="EFECTIVO")  # EFECTIVO o TRANSFERENCIA
    observacion = Column(String, nullable=True)
    usuario_id = Column(Integer, ForeignKey("usuarios.id"))
    fecha = Column(DateTime, default=datetime.utcnow)


class CuadreCajaDB(Base):
    __tablename__ = "cuadres_caja"
    id = Column(Integer, primary_key=True, index=True)
    fecha = Column(Date, nullable=False, unique=True)
    base_inicial = Column(Numeric(10, 2), default=0)
    ventas_efectivo = Column(Numeric(10, 2), default=0)
    ventas_transferencia = Column(Numeric(10, 2), default=0)
    abonos_efectivo = Column(Numeric(10, 2), default=0)
    abonos_transferencia = Column(Numeric(10, 2), default=0)
    recogidas = Column(Numeric(10, 2), default=0)
    compras_efectivo = Column(Numeric(10, 2), default=0)
    compras_credito = Column(Numeric(10, 2), default=0)
    gastos_empresa_efectivo = Column(Numeric(10, 2), default=0)
    gastos_empresa_transferencia = Column(Numeric(10, 2), default=0)
    gastos_personal_efectivo = Column(Numeric(10, 2), default=0)
    viaticos = Column(Numeric(10, 2), default=0)
    efectivo_esperado = Column(Numeric(10, 2), default=0)
    efectivo_contado = Column(Numeric(10, 2), default=0)
    diferencia = Column(Numeric(10, 2), default=0)
    transferencia_esperada = Column(Numeric(10, 2), default=0)
    transferencia_contada = Column(Numeric(10, 2), default=0)
    diferencia_transferencia = Column(Numeric(10, 2), default=0)
    observacion = Column(String, nullable=True)
    usuario_id = Column(Integer, ForeignKey("usuarios.id"))
    fecha_creacion = Column(DateTime, default=datetime.utcnow)



# ============================================
# 3. ESQUEMAS
# ============================================
class UserCreate(BaseModel):
    username: str
    password: str
    rol: str
    ubicacion_id: Optional[int] = None

class ClienteCreate(BaseModel):
    nombre: str
    telefono: Optional[str] = None
    direccion: Optional[str] = None
    barrio: Optional[str] = None
    es_distribuidor: Optional[bool] = False
    observaciones: Optional[str] = None

class MovimientoItem(BaseModel):
    tipo_pipeta_id: int
    llenos_entregados: int = 0
    vacios_recibidos: int = 0

class MovimientoClienteRequest(BaseModel):
    ubicacion_origen_id: int
    cliente_id: Optional[int] = None
    detalles: List[MovimientoItem]

class UbicacionCreate(BaseModel):
    codigo: str
    nombre: str
    tipo: str
    responsable: Optional[str] = None

class TipoPipetaCreate(BaseModel):
    codigo: str
    nombre: str

class TrasladoRequest(BaseModel):
    ubicacion_origen_id: int
    ubicacion_destino_id: int
    detalles: List[MovimientoItem]

class AjusteInventarioRequest(BaseModel):
    ubicacion_id: int
    tipo_pipeta_id: int
    cantidad_llenos: int
    cantidad_vacios: int

class AbonoRequest(BaseModel):
    monto: float
    metodo_pago: Optional[str] = "EFECTIVO"
    observacion: Optional[str] = None

class GastoCreate(BaseModel):
    descripcion: str
    monto: float
    ubicacion_id: Optional[int] = None
    mensajero_id: Optional[int] = None


class ProveedorDB(Base):
    __tablename__ = "proveedores"
    id = Column(Integer, primary_key=True, index=True)
    nombre = Column(String, nullable=False)
    nit = Column(String, nullable=True)
    telefono = Column(String, nullable=True)
    contacto = Column(String, nullable=True)
    direccion = Column(String, nullable=True)
    notas = Column(String, nullable=True)

class CompraDB(Base):
    __tablename__ = "compras"
    id = Column(Integer, primary_key=True, index=True)
    proveedor_id = Column(Integer, ForeignKey("proveedores.id"), nullable=False)
    ubicacion_id = Column(Integer, ForeignKey("ubicaciones.id"), nullable=False)
    fecha = Column(DateTime, default=datetime.utcnow)
    numero_factura = Column(String, nullable=True)
    tipo_pago = Column(String, default="EFECTIVO")
    total = Column(Numeric(12, 2), default=0)
    saldo_pendiente = Column(Numeric(12, 2), default=0)
    observacion = Column(String, nullable=True)
    usuario_id = Column(Integer, ForeignKey("usuarios.id"), nullable=True)

class CompraDetalleDB(Base):
    __tablename__ = "compra_detalles"
    id = Column(Integer, primary_key=True, index=True)
    compra_id = Column(Integer, ForeignKey("compras.id", ondelete="CASCADE"), nullable=False)
    tipo_pipeta_id = Column(Integer, ForeignKey("tipos_pipeta.id"), nullable=False)
    cantidad_llenos = Column(Integer, default=0)
    precio_unitario = Column(Numeric(12, 2), default=0)
    subtotal = Column(Numeric(12, 2), default=0)

class EstadoUpdate(BaseModel):
    estado: str

class ReasignarRequest(BaseModel):
    mensajero_id: int

# ============================================
# 4. HELPERS
# ============================================
def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

def verify_password(plain, hashed): return pwd_context.verify(plain, hashed)
def get_password_hash(password): return pwd_context.hash(password)

def create_access_token(data: dict):
    to_encode = data.copy()
    expire = datetime.utcnow() + timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES)
    to_encode.update({"exp": expire})
    return jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)

async def get_current_user(token: str = Depends(oauth2_scheme), db: Session = Depends(get_db)):
    credentials_exception = HTTPException(status_code=401, detail="Credenciales inválidas")
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        username: str = payload.get("sub")
        if username is None:
            raise credentials_exception
    except JWTError:
        raise credentials_exception
    user = db.query(UsuarioDB).filter(UsuarioDB.username == username).first()
    if user is None:
        raise credentials_exception
    return user

MARCAS_MAP = {"R": "Roscogas", "G": "Gases de Antioquia", "F": "Fedegas", "C": "CIC", "V": "Vidagas", "GP": "Gas Pais"}

def obtener_marca(codigo: str) -> str:
    letras = re.match(r"([A-Z]+)", codigo.upper())
    return MARCAS_MAP.get(letras.group(1), "Otras") if letras else "Otras"

def _save_upload(file: UploadFile, prefix: str) -> str:
    """Guarda un archivo de forma segura. Devuelve la ruta pública (/uploads/...)."""
    if file is None:
        return None
    if file.size is not None and file.size > MAX_UPLOAD_BYTES:
        raise HTTPException(400, "La imagen supera el tamaño máximo de 5MB")
    safe_name = re.sub(r"[^A-Za-z0-9._-]", "_", file.filename or "archivo")
    file_location = f"uploads/{prefix}_{datetime.now().timestamp()}_{safe_name}"
    with open(file_location, "wb") as buffer:
        shutil.copyfileobj(file.file, buffer)
    return f"/{file_location}"

def _audit(db, ubicacion_id, tipo_pipeta_id, delta_llenos, delta_vacios, tipo, referencia_id, usuario_id):
    """Registra un movimiento de inventario en el log de auditoría."""
    db.add(MovimientoInventarioDB(
        ubicacion_id=ubicacion_id, tipo_pipeta_id=tipo_pipeta_id,
        delta_llenos=delta_llenos, delta_vacios=delta_vacios,
        tipo=tipo, referencia_id=referencia_id, usuario_id=usuario_id,
    ))

def _rango_hoy_utc():
    """Devuelve (inicio_utc, fin_utc) del día actual en zona horaria Bogotá (UTC-5)."""
    ahora_local = datetime.now(BOGOTA_OFFSET)
    inicio_local = datetime.combine(ahora_local.date(), datetime.min.time(), tzinfo=BOGOTA_OFFSET)
    fin_local = inicio_local + timedelta(days=1)
    return (
        inicio_local.astimezone(timezone.utc).replace(tzinfo=None),
        fin_local.astimezone(timezone.utc).replace(tzinfo=None),
    )

def _liberar_si_sin_pendientes(db, mensajero_id):
    """Pasa al mensajero a DISPONIBLE si no le quedan pedidos PENDIENTES."""
    if not mensajero_id:
        return
    pendientes = db.query(VentaDB).filter(
        VentaDB.mensajero_id == mensajero_id,
        VentaDB.estado_entrega == "PENDIENTE",
    ).count()
    if pendientes == 0:
        m = db.query(UsuarioDB).filter(UsuarioDB.id == mensajero_id).first()
        if m:
            m.estado = "DISPONIBLE"


def _devolver_stock_de_venta(db, venta, usuario_id, tipo_evento):
    """Devuelve los cilindros al inventario (usado al anular una venta o reportar novedad)"""
    inv_l = db.query(InventarioDB).filter(
        InventarioDB.ubicacion_id == venta.ubicacion_id, 
        InventarioDB.tipo_pipeta_id == venta.tipo_pipeta_id
     ).with_for_update().first()
    
    if inv_l:
        inv_l.cantidad_llenos += venta.cantidad
        _audit(db, venta.ubicacion_id, venta.tipo_pipeta_id, venta.cantidad, 0, tipo_evento, venta.id, usuario_id)

    if not venta.es_venta_cilindro and venta.tipo_pipeta_recibe_id and venta.cantidad_recibe > 0:
        inv_v = db.query(InventarioDB).filter(
            InventarioDB.ubicacion_id == venta.ubicacion_id, 
            InventarioDB.tipo_pipeta_id == venta.tipo_pipeta_recibe_id
        ).with_for_update().first()
        if inv_v and inv_v.cantidad_vacios >= venta.cantidad_recibe:
            inv_v.cantidad_vacios -= venta.cantidad_recibe
            _audit(db, venta.ubicacion_id, venta.tipo_pipeta_recibe_id, 0, -venta.cantidad_recibe, tipo_evento, venta.id, usuario_id)
# ============================================
# 5. LIFESPAN (reemplaza on_event deprecado)
# ============================================
def crear_datos_iniciales():
    db = SessionLocal()
    try:
        ubicaciones = [
            ("BOD-01", "Bodega Principal", "BODEGA", "Admin"),
            ("BOD-02", "Bodega Auxiliar", "BODEGA", "Admin"),
            ("MOD-01", "Módulo Calatrava", "MODULO", "Humberto"),
        ]
        for cod, nom, tip, resp in ubicaciones:
            if not db.query(UbicacionDB).filter(UbicacionDB.codigo == cod).first():
                db.add(UbicacionDB(codigo=cod, nombre=nom, tipo=tip, responsable=resp))

        pipetas = [
            ("R10", "Roscogas 10lb"), ("R20", "Roscogas 20lb"), ("R40", "Roscogas 40lb"),
            ("V10", "Vidagas 10lb"), ("V40", "Vidagas 40lb"),
        ]
        for codigo, nombre in pipetas:
            if not db.query(TipoPipetaDB).filter(TipoPipetaDB.codigo == codigo).first():
                db.add(TipoPipetaDB(codigo=codigo, nombre=nombre))

        if not db.query(UsuarioDB).filter(UsuarioDB.username == "admin").first():
            db.add(UsuarioDB(username="admin", hashed_password=get_password_hash("admin123"), rol="ADMIN"))
        if not db.query(UsuarioDB).filter(UsuarioDB.username == "mensajero1").first():
            db.add(UsuarioDB(username="mensajero1", hashed_password=get_password_hash("123456"), rol="MENSAJERO"))

        db.commit()
        print("✅ Base de datos inicializada")
    except Exception as e:
        print(f"❌ Error inicializando DB: {e}")
    finally:
        db.close()

@asynccontextmanager
async def lifespan(app: FastAPI):
    Base.metadata.create_all(bind=engine)
    crear_datos_iniciales()
    yield

# ============================================
# 6. APP
# ============================================
app = FastAPI(lifespan=lifespan)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

os.makedirs("uploads", exist_ok=True)
app.mount("/uploads", StaticFiles(directory="uploads"), name="uploads")

# ============================================
# 7. ENDPOINTS
# ============================================

@app.post("/api/v1/login")
async def login(form_data: OAuth2PasswordRequestForm = Depends(), db: Session = Depends(get_db)):
    user = db.query(UsuarioDB).filter(UsuarioDB.username == form_data.username).first()
    if not user or not verify_password(form_data.password, user.hashed_password):
        raise HTTPException(status_code=400, detail="Usuario o contraseña incorrectos")
    token = create_access_token(data={"sub": user.username})
    return {
        "access_token": token, "token_type": "bearer", "rol": user.rol,
        "ubicacion_id": user.ubicacion_id, "nombre": user.username, "estado": user.estado,
    }

@app.get("/api/v1/me")
def me(current_user: UsuarioDB = Depends(get_current_user)):
    """Valida el token vigente y devuelve info del usuario."""
    return {
        "id": current_user.id, "username": current_user.username,
        "rol": current_user.rol, "ubicacion_id": current_user.ubicacion_id,
        "estado": current_user.estado,
    }

@app.get("/api/v1/dashboard/resumen")
def dashboard_resumen(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    inicio, fin = _rango_hoy_utc()
    ventas_hoy = db.query(func.sum(VentaDB.total)).filter(
        VentaDB.fecha >= inicio, VentaDB.fecha < fin,
        VentaDB.estado_entrega.notin_(["NOVEDAD", "ANULADA"]),
    ).scalar() or 0
    en_calle = db.query(func.sum(VentaDB.cantidad)).filter(
        VentaDB.estado_entrega == "PENDIENTE",
    ).scalar() or 0
    clientes_deuda = db.query(func.count(ClienteDB.id)).filter(
        ClienteDB.saldo_cartera > 0,
    ).scalar() or 0
    return {
        "ventas_hoy": float(ventas_hoy),
        "cilindros_en_calle": int(en_calle),
        "clientes_con_deuda": int(clientes_deuda),
    }

@app.get("/api/v1/usuarios/mensajeros")
def listar_mensajeros(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    mensajeros = db.query(UsuarioDB).filter(UsuarioDB.rol == "MENSAJERO").all()
    # Auto-liberar mensajeros atascados en OCUPADO sin pedidos pendientes
    for m in mensajeros:
        if m.estado == "OCUPADO":
            pendientes = db.query(VentaDB).filter(
                VentaDB.mensajero_id == m.id,
                VentaDB.estado_entrega == "PENDIENTE",
            ).count()
            if pendientes == 0:
                m.estado = "DISPONIBLE"
    db.commit()
    return [{
        "id": m.id, "username": m.username, "rol": m.rol,
        "ubicacion_id": m.ubicacion_id, "estado": m.estado
    } for m in mensajeros]

@app.post("/api/v1/usuarios/{usuario_id}/liberar")
def liberar_mensajero(usuario_id: int, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    u = db.query(UsuarioDB).filter(UsuarioDB.id == usuario_id, UsuarioDB.rol == "MENSAJERO").first()
    if not u:
        raise HTTPException(404, "Mensajero no encontrado")
    u.estado = "DISPONIBLE"
    db.commit()
    return {"status": "success", "mensaje": f"{u.username} liberado"}

@app.get("/api/v1/clientes")
def listar_clientes(
    q: Optional[str] = None,
    limit: int = 200,
    db: Session = Depends(get_db),
    current_user: UsuarioDB = Depends(get_current_user),
):
    query = db.query(ClienteDB)
    if q:
        like = f"%{q}%"
        query = query.filter(
            (ClienteDB.telefono.ilike(like)) |
            (ClienteDB.nombre.ilike(like))
        )
        limit = 50
    clientes = query.order_by(ClienteDB.nombre).limit(limit).all()
    return [{
        "id": c.id,
        "nombre": c.nombre,
        "telefono": c.telefono,
        "direccion": c.direccion,
        "barrio": c.barrio,
        "saldo_cartera": float(c.saldo_cartera or 0),
        "es_distribuidor": c.es_distribuidor,
        "observaciones": c.observaciones,
    } for c in clientes]
   
@app.post("/api/v1/clientes")
def crear_cliente(data: ClienteCreate, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    if not data.nombre.strip():
        raise HTTPException(400, "Nombre requerido")
    
    # AQUÍ ESTÁ LA LÍNEA NUEVA:
    nuevo = ClienteDB(
        nombre=data.nombre.strip(), 
        telefono=data.telefono, 
        direccion=data.direccion, 
        barrio=data.barrio,
        es_distribuidor=data.es_distribuidor,
        observaciones=data.observaciones
    )
    
    db.add(nuevo); db.commit(); db.refresh(nuevo)
    return nuevo

@app.put("/api/v1/clientes/{cliente_id}")
def editar_cliente(cliente_id: int, data: ClienteCreate, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    cliente = db.query(ClienteDB).filter(ClienteDB.id == cliente_id).first()
    if not cliente:
        raise HTTPException(404, "Cliente no encontrado")
    cliente.nombre = data.nombre
    cliente.telefono = data.telefono
    cliente.direccion = data.direccion
    cliente.barrio = data.barrio # <-- AQUÍ ESTÁ LA LÍNEA NUEVA
    cliente.es_distribuidor = data.es_distribuidor
    cliente.observaciones = data.observaciones
    db.commit()
    return {"status": "success"}

@app.delete("/api/v1/clientes/{cliente_id}")
def eliminar_cliente(cliente_id: int, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    cliente = db.query(ClienteDB).filter(ClienteDB.id == cliente_id).first()
    if not cliente:
        raise HTTPException(404, "Cliente no encontrado")
    db.delete(cliente); db.commit()
    return {"status": "success"}

@app.get("/api/v1/ubicaciones")
def listar_ubicaciones(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    query = db.query(UbicacionDB)
    if current_user.rol == "OPERARIO":
        query = query.filter(UbicacionDB.id == current_user.ubicacion_id)
    return [{
        "id": u.id, "codigo": u.codigo, "nombre": u.nombre,
        "tipo": u.tipo, "responsable": u.responsable
    } for u in query.all()]

@app.post("/api/v1/ubicaciones")
def crear_ubicacion(data: UbicacionCreate, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    if db.query(UbicacionDB).filter(UbicacionDB.codigo == data.codigo.upper()).first():
        raise HTTPException(400, "Código ya existe")
    nueva = UbicacionDB(codigo=data.codigo.upper(), nombre=data.nombre, tipo=data.tipo.upper(), responsable=data.responsable)
    db.add(nueva); db.commit(); db.refresh(nueva)
    return {"status": "success", "mensaje": f"Ubicación {nueva.codigo} creada"}

@app.get("/api/v1/tipos-pipeta")
def listar_tipos_pipeta(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
       return [{
        "id": t.id, "codigo": t.codigo, "nombre": t.nombre
    } for t in db.query(TipoPipetaDB).all()]

@app.post("/api/v1/tipos-pipeta")
def crear_tipo_pipeta(data: TipoPipetaCreate, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    if db.query(TipoPipetaDB).filter(TipoPipetaDB.codigo == data.codigo.upper()).first():
        raise HTTPException(400, "Código ya existe")
    nuevo = TipoPipetaDB(codigo=data.codigo.upper(), nombre=data.nombre)
    db.add(nuevo); db.commit(); db.refresh(nuevo)
    return {"status": "success", "mensaje": f"Pipeta {nuevo.codigo} creada"}

@app.get("/api/v1/inventario/{ubicacion_id}")
def obtener_inventario(ubicacion_id: int, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    tipos = db.query(TipoPipetaDB).all()
    inventario_real = db.query(InventarioDB).filter(InventarioDB.ubicacion_id == ubicacion_id).all()
    resultado = []
    for t in tipos:
        inv = next((i for i in inventario_real if i.tipo_pipeta_id == t.id), None)
        resultado.append({
            "tipo_pipeta_id": t.id, "codigo": t.codigo, "nombre": t.nombre,
            "marca": obtener_marca(t.codigo),
            "cantidad_llenos": inv.cantidad_llenos if inv else 0,
            "cantidad_vacios": inv.cantidad_vacios if inv else 0,
        })
    return resultado

# --- MOVIMIENTO A CLIENTE (venta) ---
@app.post("/api/v1/movimientos/cliente")
async def movimiento_cliente(
    cliente_id: int = Form(...),
    tipo_pago: str = Form(...),
    tipo_pipeta_entrega_id: int = Form(...),
    cantidad_entrega: int = Form(...),
    tipo_pipeta_recibe_id: Optional[int] = Form(None),
    cantidad_recibe: int = Form(0),
    precio_unitario: float = Form(...),
    precio_cilindro: float = Form(0),
    es_venta_cilindro: bool = Form(False),
    hora_programada: Optional[str] = Form(None),
    observacion_pedido: Optional[str] = Form(None),
    foto_comprobante: UploadFile = File(None),
    foto_entrega: UploadFile = File(None),
    db: Session = Depends(get_db),
    current_user: UsuarioDB = Depends(get_current_user),
):
    if cantidad_entrega <= 0 or precio_unitario < 0:
        raise HTTPException(400, "Cantidades o precios inválidos")
    if tipo_pago not in ("EFECTIVO", "TRANSFERENCIA", "CREDITO"):
        raise HTTPException(400, "Tipo de pago inválido")

    ruta_comprobante = _save_upload(foto_comprobante, "comprobante")
    ruta_entrega = _save_upload(foto_entrega, "entrega")

    fecha_prog = None
    if hora_programada:
        try:
            fecha_prog = datetime.fromisoformat(hora_programada)
        except ValueError:
            pass

    total = (Decimal(str(cantidad_entrega)) * Decimal(str(precio_unitario))) + Decimal(str(precio_cilindro))
    
    # Si es venta de cilindro, nunca se recibe envase
    cant_recibe_real = 0 if es_venta_cilindro else cantidad_recibe
    pipeta_recibe_real = None if es_venta_cilindro else tipo_pipeta_recibe_id

    nueva_venta = VentaDB(
        cliente_id=cliente_id,
        usuario_id=current_user.id,
        tipo_pipeta_id=tipo_pipeta_entrega_id,
        tipo_pipeta_recibe_id=pipeta_recibe_real,
        cantidad=cantidad_entrega,
        cantidad_recibe=cant_recibe_real,
        precio_unitario=precio_unitario,
        precio_cilindro=precio_cilindro,
        total=total,
        tipo_pago=tipo_pago,
        observacion_pedido=observacion_pedido,
        foto_comprobante=ruta_comprobante,
        foto_entrega=ruta_entrega,
        es_venta_cilindro=es_venta_cilindro,
        hora_programada=fecha_prog,
        estado_entrega="PENDIENTE_ASIGNACION"
    )

    db.add(nueva_venta)
    db.flush()

    if tipo_pago == "CREDITO":
        cliente = db.query(ClienteDB).filter(ClienteDB.id == cliente_id).first()
        if cliente:
            cliente.saldo_cartera = Decimal(str(cliente.saldo_cartera)) + total

    db.commit()
    return {"status": "success", "mensaje": f"Pedido creado. Total: ${float(total):.2f}"}

class DespachoRequest(BaseModel):
    mensajero_id: int

@app.post("/api/v1/ventas/{venta_id}/despachar")
def despachar_pedido(venta_id: int, data: DespachoRequest, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    venta = db.query(VentaDB).filter(VentaDB.id == venta_id).first()
    if not venta:
        raise HTTPException(404, "Pedido no encontrado")
    if venta.estado_entrega != "PENDIENTE_ASIGNACION":
        raise HTTPException(400, "Este pedido ya fue despachado o anulado")

    mensajero = db.query(UsuarioDB).filter(UsuarioDB.id == data.mensajero_id, UsuarioDB.rol == "MENSAJERO").first()
    if not mensajero:
        raise HTTPException(404, "Mensajero no encontrado")
    if not mensajero.ubicacion_id:
        raise HTTPException(400, "El mensajero no tiene una bodega asignada en su perfil")

    # Asignar bodega y mensajero
    venta.ubicacion_id = mensajero.ubicacion_id
    venta.mensajero_id = mensajero.id
    venta.estado_entrega = "PENDIENTE"

    # Descontar inventario (Consulta directa)
    inv_entrega = db.query(InventarioDB).filter(
    InventarioDB.ubicacion_id == venta.ubicacion_id,
    InventarioDB.tipo_pipeta_id == venta.tipo_pipeta_id,
  ).with_for_update().first()
    if not inv_entrega or inv_entrega.cantidad_llenos < venta.cantidad:
        raise HTTPException(400, f"Stock insuficiente en la bodega asignada para este pedido")
    inv_entrega.cantidad_llenos -= venta.cantidad


    # Registrar auditoría
    try:
        _audit(db, venta.ubicacion_id, venta.tipo_pipeta_id, -venta.cantidad, 0, "VENTA", venta.id, current_user.id)
    except NameError:
        pass # Si _audit tampoco existe, que no detenga el despacho

    mensajero.estado = "OCUPADO"
    db.commit()
    return {"status": "success", "mensaje": f"Pedido despachado a {mensajero.username}"}

# --- TRASLADO ENTRE UBICACIONES ---
@app.post("/api/v1/movimientos/traslado")
def movimiento_traslado(data: TrasladoRequest, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    if data.ubicacion_origen_id == data.ubicacion_destino_id:
        raise HTTPException(400, "Origen igual a destino")

    for item in data.detalles:
        inv_o = db.query(InventarioDB).filter(
    InventarioDB.ubicacion_id == data.ubicacion_origen_id,
    InventarioDB.tipo_pipeta_id == item.tipo_pipeta_id,
     ).with_for_update().first()
        
        if not inv_o or inv_o.cantidad_llenos < item.llenos_entregados:
            raise HTTPException(400, f"Stock de llenos insuficiente en origen para pipeta {item.tipo_pipeta_id}")
        if inv_o.cantidad_vacios < item.vacios_recibidos:
            raise HTTPException(400, f"Stock de vacíos insuficiente en origen para pipeta {item.tipo_pipeta_id}")

        inv_o.cantidad_llenos -= item.llenos_entregados
        inv_o.cantidad_vacios -= item.vacios_recibidos

        inv_d = db.query(InventarioDB).filter(
            InventarioDB.ubicacion_id == data.ubicacion_destino_id,
            InventarioDB.tipo_pipeta_id == item.tipo_pipeta_id,
        ).with_for_update(). first()
        if not inv_d:
            inv_d = InventarioDB(ubicacion_id=data.ubicacion_destino_id, tipo_pipeta_id=item.tipo_pipeta_id)
            db.add(inv_d); db.flush()
        inv_d.cantidad_llenos += item.llenos_entregados
        inv_d.cantidad_vacios += item.vacios_recibidos

        _audit(db, data.ubicacion_origen_id, item.tipo_pipeta_id, -item.llenos_entregados, -item.vacios_recibidos, "TRASLADO_ORIGEN", None, current_user.id)
        _audit(db, data.ubicacion_destino_id, item.tipo_pipeta_id, item.llenos_entregados, item.vacios_recibidos, "TRASLADO_DESTINO", None, current_user.id)

    db.commit()
    return {"status": "success", "mensaje": "Traslado registrado"}

@app.get("/api/v1/tablero")
def obtener_inventario_completo(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    ubicaciones = db.query(UbicacionDB).all()
    tipos = db.query(TipoPipetaDB).all()
    inventario_real = db.query(InventarioDB).all()
    resultado = []
    for u in ubicaciones:
        detalle_pipetas = []
        for t in tipos:
            inv = next((i for i in inventario_real if i.ubicacion_id == u.id and i.tipo_pipeta_id == t.id), None)
            if inv and (inv.cantidad_llenos > 0 or inv.cantidad_vacios > 0):
                detalle_pipetas.append({
                    "codigo": t.codigo, "marca": obtener_marca(t.codigo),
                    "llenos": inv.cantidad_llenos, "vacios": inv.cantidad_vacios,
                })
        resultado.append({
            "id": u.id, "codigo": u.codigo, "nombre": u.nombre,
            "tipo": u.tipo, "responsable": u.responsable, "pipetas": detalle_pipetas,
        })
    return resultado

@app.post("/api/v1/inventario/ajuste")
def ajustar_stock_inicial(data: AjusteInventarioRequest, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    if data.cantidad_llenos < 0 or data.cantidad_vacios < 0:
        raise HTTPException(400, "Cantidades no pueden ser negativas")
    inv = db.query(InventarioDB).filter(
        InventarioDB.ubicacion_id == data.ubicacion_id,
        InventarioDB.tipo_pipeta_id == data.tipo_pipeta_id,
    ).with_for_update().first()
    if not inv:
        inv = InventarioDB(ubicacion_id=data.ubicacion_id, tipo_pipeta_id=data.tipo_pipeta_id)
        db.add(inv); db.flush()
    delta_l = data.cantidad_llenos - inv.cantidad_llenos
    delta_v = data.cantidad_vacios - inv.cantidad_vacios
    inv.cantidad_llenos = data.cantidad_llenos
    inv.cantidad_vacios = data.cantidad_vacios
    _audit(db, data.ubicacion_id, data.tipo_pipeta_id, delta_l, delta_v, "AJUSTE", None, current_user.id)
    db.commit()
    return {"status": "success", "mensaje": "Stock ajustado"}

@app.get("/api/v1/inventario/auditoria/{ubicacion_id}")
def auditoria_inventario(ubicacion_id: int, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    movs = db.query(MovimientoInventarioDB).filter(
        MovimientoInventarioDB.ubicacion_id == ubicacion_id,
    ).order_by(MovimientoInventarioDB.fecha.desc()).limit(200).all()
    return [{
        "id": m.id, "fecha": m.fecha.strftime("%Y-%m-%d %H:%M"),
        "tipo_pipeta_id": m.tipo_pipeta_id, "delta_llenos": m.delta_llenos,
        "delta_vacios": m.delta_vacios, "tipo": m.tipo, "referencia_id": m.referencia_id,
    } for m in movs]

@app.get("/api/v1/ventas")
def listar_ventas(
    skip: int = 0, limit: int = 100,
    desde: Optional[str] = None, hasta: Optional[str] = None,
    estado: Optional[str] = None,
    db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user),
):
    q = db.query(VentaDB)
    if desde:
        try:
            q = q.filter(VentaDB.fecha >= datetime.fromisoformat(desde))
        except ValueError:
            raise HTTPException(400, "Formato de fecha 'desde' inválido (YYYY-MM-DD)")
    if hasta:
        try:
            q = q.filter(VentaDB.fecha <= datetime.fromisoformat(hasta))
        except ValueError:
            raise HTTPException(400, "Formato de fecha 'hasta' inválido (YYYY-MM-DD)")
    if estado:
        q = q.filter(VentaDB.estado_entrega == estado.upper())

    ventas = q.order_by(VentaDB.fecha.desc()).offset(skip).limit(min(limit, 500)).all()
    resultado = []
    for v in ventas:
        cliente = db.query(ClienteDB).filter(ClienteDB.id == v.cliente_id).first()
        mensajero = db.query(UsuarioDB).filter(UsuarioDB.id == v.mensajero_id).first()
        pipeta = db.query(TipoPipetaDB).filter(TipoPipetaDB.id == v.tipo_pipeta_id).first()
        resultado.append({
            "id": v.id, "fecha": v.fecha.strftime("%Y-%m-%d %H:%M"),
            "cliente": cliente.nombre if cliente else "Cliente Ocasional",
            "mensajero": mensajero.username if mensajero else "N/A",
            "tipo_pipeta_id": v.tipo_pipeta_id,
            "pipeta": pipeta.codigo if pipeta else "N/A",
            "cantidad": v.cantidad, "total": float(v.total),
            "tipo_pago": v.tipo_pago,
            "es_venta_cilindro": v.es_venta_cilindro,
            "foto_comprobante": v.foto_comprobante,
            "foto_entrega": v.foto_entrega,
            "estado_entrega": v.estado_entrega,
            "foto_novedad": v.foto_novedad,
            "alerta_vacio": v.estado_entrega == "NOVEDAD_VACIO",
            "es_venta_mayorista": v.es_venta_mayorista,
            "observacion_pedido": v.observacion_pedido,
            "precio_cilindro": float(v.precio_cilindro) if v.precio_cilindro else 0,
            "cantidad_recibe": 0 if v.es_venta_cilindro else (v.cantidad_recibe or 0),
        })
    return resultado

@app.get("/api/v1/usuarios")
def listar_usuarios(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    usuarios = db.query(UsuarioDB).all()
    return [{
        "id": u.id, "username": u.username, "rol": u.rol, 
        "estado": u.estado, "telefono": u.telefono, 
        "direccion": u.direccion, "notas": u.notas
    } for u in usuarios]

@app.post("/api/v1/usuarios")
def crear_usuario(data: UserCreate, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    if db.query(UsuarioDB).filter(UsuarioDB.username == data.username).first():
        raise HTTPException(400, "El nombre de usuario ya existe")
    if len(data.password) < 6:
        raise HTTPException(400, "La contraseña debe tener al menos 6 caracteres")
    nuevo = UsuarioDB(
        username=data.username,
        hashed_password=get_password_hash(data.password),
        rol=data.rol.upper(),
        ubicacion_id=data.ubicacion_id,
    )
    db.add(nuevo); db.commit(); db.refresh(nuevo)
    return {"status": "success", "mensaje": f"Usuario {nuevo.username} creado"}

@app.post("/api/v1/clientes/{cliente_id}/abono")
def abonar_cartera(cliente_id: int, data: AbonoRequest, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    cliente = db.query(ClienteDB).filter(ClienteDB.id == cliente_id).first()
    if not cliente:
        raise HTTPException(404, "Cliente no encontrado")
    if data.monto <= 0:
        raise HTTPException(400, "El monto debe ser mayor a 0")
    metodo = (data.metodo_pago or "EFECTIVO").upper()
    if metodo not in ("EFECTIVO", "TRANSFERENCIA"):
        raise HTTPException(400, "Método de pago inválido")
    cliente.saldo_cartera = Decimal(str(cliente.saldo_cartera)) - Decimal(str(data.monto))
    if cliente.saldo_cartera < 0:
        cliente.saldo_cartera = Decimal("0")
    db.add(AbonoClienteDB(
        cliente_id=cliente_id,
        monto=data.monto,
        metodo_pago=metodo,
        observacion=data.observacion,
        usuario_id=current_user.id,
    ))
    db.commit()
    return {"status": "success", "mensaje": f"Abono registrado. Nuevo saldo: ${cliente.saldo_cartera}"}


@app.post("/api/v1/gastos")
async def crear_gasto(
    descripcion: str = Form(...),
    monto: float = Form(...),
    ubicacion_id: Optional[int] = Form(None),
    mensajero_id: Optional[int] = Form(None),
    foto_recibo: UploadFile = File(None),
    db: Session = Depends(get_db), 
    current_user: UsuarioDB = Depends(get_current_user)
):
    if current_user.rol not in ("ADMIN", "MENSAJERO"):
        raise HTTPException(403, "Sin permiso para registrar gastos")
    if monto <= 0:
        raise HTTPException(400, "El monto debe ser mayor a 0")
    
    if current_user.rol == "MENSAJERO":
        if mensajero_id is not None and mensajero_id != current_user.id:
            raise HTTPException(403, "No puedes registrar gastos de otro mensajero")
        mensajero_id = current_user.id

    # Guardamos la foto si existe
    ruta_foto = _save_upload(foto_recibo, "gasto")

    nuevo = GastoDB(
        descripcion=descripcion, 
        monto=monto,
        usuario_id=current_user.id, 
        ubicacion_id=ubicacion_id,
        mensajero_id=mensajero_id,
        origen="PERSONAL",
        foto_recibo=ruta_foto # <--- Guardamos la ruta
    )
    db.add(nuevo); db.commit()
    return {"status": "success", "mensaje": "Gasto registrado exitosamente"}

@app.get("/api/v1/finanzas")
def obtener_finanzas(
    desde: Optional[str] = None,
    hasta: Optional[str] = None,
    db: Session = Depends(get_db),
    current_user: UsuarioDB = Depends(get_current_user),
):
    hoy_local = datetime.now(BOGOTA_OFFSET).date()
    fecha_ini = datetime.strptime(desde, "%Y-%m-%d").date() if desde else hoy_local
    fecha_fin = datetime.strptime(hasta, "%Y-%m-%d").date() if hasta else fecha_ini

    inicio = datetime.combine(fecha_ini, datetime.min.time())
    fin = datetime.combine(fecha_fin, datetime.max.time())

    # VENTAS en el rango
    ventas_q = db.query(VentaDB).filter(
        VentaDB.fecha >= inicio, VentaDB.fecha <= fin,
        VentaDB.estado_entrega.notin_(["ANULADA", "NOVEDAD"]),
    ).all()
    total_ventas = sum(float(v.total) for v in ventas_q)
    total_efectivo = sum(float(v.total) for v in ventas_q if v.tipo_pago == "EFECTIVO")
    total_transferencia = sum(float(v.total) for v in ventas_q if v.tipo_pago == "TRANSFERENCIA")
    total_credito = sum(float(v.total) for v in ventas_q if v.tipo_pago == "CREDITO")

    # ABONOS en el rango
    abonos_q = db.query(AbonoClienteDB).filter(
        AbonoClienteDB.fecha >= inicio, AbonoClienteDB.fecha <= fin,
    ).all()
    total_abonos = sum(float(a.monto) for a in abonos_q)
    total_abonos_efectivo = sum(float(a.monto) for a in abonos_q if a.metodo_pago == "EFECTIVO")
    total_abonos_transferencia = sum(float(a.monto) for a in abonos_q if a.metodo_pago == "TRANSFERENCIA")

    # GASTOS en el rango (solo aprobados)
    gastos_q = db.query(GastoDB).filter(
        GastoDB.fecha >= inicio, GastoDB.fecha <= fin,
        GastoDB.aprobado == True,
    ).all()
    total_gastos = sum(float(g.monto) for g in gastos_q)
    total_gastos_personal = sum(float(g.monto) for g in gastos_q if (g.origen or "PERSONAL") == "PERSONAL")
    total_gastos_empresa = sum(float(g.monto) for g in gastos_q if (g.origen or "PERSONAL") == "EMPRESA")

    # COMPRAS en el rango (salen de caja, reducen el balance)
    compras_q = db.query(CompraDB).filter(
        CompraDB.fecha >= inicio, CompraDB.fecha <= fin,
    ).all()
    total_compras = sum(float(c.total) for c in compras_q)

    ingresos = total_ventas + total_abonos
    egresos = total_gastos + total_compras
    balance = ingresos - egresos

    # Historial de gastos (para mostrar en la lista)
       # Usuarios para mapear el nombre
    usuario_ids = set()
    for g in gastos_q:
        if g.usuario_id:
            usuario_ids.add(g.usuario_id)
        if g.mensajero_id:
            usuario_ids.add(g.mensajero_id)
    usuarios_map = {}
    if usuario_ids:
        for u in db.query(UsuarioDB).filter(UsuarioDB.id.in_(usuario_ids)).all():
            usuarios_map[u.id] = u.username

    # Historial de gastos (para mostrar en la lista)
    historial_gastos = []
    for g in gastos_q:
        uid = g.usuario_id or g.mensajero_id
        historial_gastos.append({
            "id": g.id,
            "descripcion": g.descripcion,
            "monto": float(g.monto),
            "fecha": g.fecha.strftime("%Y-%m-%d %H:%M"),
            "aprobado": g.aprobado,
            "origen": g.origen,
            "asignado_a": usuarios_map.get(uid, "N/A"),
            "foto_recibo": g.foto_recibo,
        })
        
    return {
        "desde": fecha_ini.strftime("%Y-%m-%d"),
        "hasta": fecha_fin.strftime("%Y-%m-%d"),
        "ingresos": ingresos,
        "egresos": egresos,
        "balance": balance,
        "efectivo": total_efectivo + total_abonos_efectivo,
        "transferencia": total_transferencia + total_abonos_transferencia,
        "credito": total_credito,
        "gastos_personal": total_gastos_personal,
        "gastos_empresa": total_gastos_empresa,
        "historial_gastos": historial_gastos,
    }

@app.get("/api/v1/finanzas/cuadre")
def calcular_cuadre_caja(
    desde: Optional[str] = None,
    hasta: Optional[str] = None,
    db: Session = Depends(get_db),
    current_user: UsuarioDB = Depends(get_current_user),
):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")

    hoy_local = datetime.now(BOGOTA_OFFSET).date()
    fecha_ini = datetime.strptime(desde, "%Y-%m-%d").date() if desde else hoy_local
    fecha_fin = datetime.strptime(hasta, "%Y-%m-%d").date() if hasta else fecha_ini
    inicio = datetime.combine(fecha_ini, datetime.min.time())
    fin = datetime.combine(fecha_fin, datetime.max.time())

    ventas = db.query(VentaDB).filter(
        VentaDB.fecha >= inicio, VentaDB.fecha <= fin,
        VentaDB.estado_entrega.notin_(["NOVEDAD", "ANULADA"]),
    ).all()
    ventas_efectivo = sum((Decimal(str(v.total)) for v in ventas if v.tipo_pago == "EFECTIVO"), Decimal("0"))
    ventas_transferencia = sum((Decimal(str(v.total)) for v in ventas if v.tipo_pago == "TRANSFERENCIA"), Decimal("0"))

    abonos = db.query(AbonoClienteDB).filter(
        AbonoClienteDB.fecha >= inicio, AbonoClienteDB.fecha <= fin
    ).all()
    abonos_efectivo = sum((Decimal(str(a.monto)) for a in abonos if a.metodo_pago == "EFECTIVO"), Decimal("0"))
    abonos_transferencia = sum((Decimal(str(a.monto)) for a in abonos if a.metodo_pago == "TRANSFERENCIA"), Decimal("0"))

    recogidas = db.query(func.sum(RecogidaDB.monto)).filter(
        RecogidaDB.estado == "CONFIRMADA",
        RecogidaDB.fecha_confirmacion >= inicio, RecogidaDB.fecha_confirmacion <= fin,
    ).scalar() or 0

    compras = db.query(CompraDB).filter(CompraDB.fecha >= inicio, CompraDB.fecha <= fin).all()
    compras_efectivo = sum((Decimal(str(c.total)) for c in compras if c.tipo_pago == "EFECTIVO"), Decimal("0"))
    compras_credito = sum((Decimal(str(c.total)) for c in compras if c.tipo_pago == "CREDITO"), Decimal("0"))

    gastos = db.query(GastoDB).filter(
        GastoDB.fecha >= inicio, GastoDB.fecha <= fin,
        GastoDB.aprobado == True,
    ).all()
    gastos_empresa_efectivo = sum((Decimal(str(g.monto)) for g in gastos if g.origen == "EMPRESA" and g.metodo_pago == "EFECTIVO"), Decimal("0"))
    gastos_empresa_transferencia = sum((Decimal(str(g.monto)) for g in gastos if g.origen == "EMPRESA" and g.metodo_pago == "TRANSFERENCIA"), Decimal("0"))
    gastos_personal_efectivo = sum((Decimal(str(g.monto)) for g in gastos if g.origen == "PERSONAL" and g.metodo_pago == "EFECTIVO"), Decimal("0"))

    viaticos = db.query(ViaticoDB).filter(ViaticoDB.fecha >= inicio, ViaticoDB.fecha <= fin).all()
    total_viaticos = sum((Decimal(str(v.monto_entregado)) for v in viaticos), Decimal("0"))

    cuadre_anterior = db.query(CuadreCajaDB).filter(
        CuadreCajaDB.fecha < fecha_ini
    ).order_by(CuadreCajaDB.fecha.desc()).first()
    base_inicial = Decimal(str(cuadre_anterior.efectivo_contado)) if cuadre_anterior else Decimal("0")

    efectivo_esperado = (
        base_inicial + ventas_efectivo + abonos_efectivo + Decimal(str(recogidas))
        - compras_efectivo - gastos_empresa_efectivo - gastos_personal_efectivo - total_viaticos
    )
    transferencia_esperada = ventas_transferencia + abonos_transferencia - gastos_empresa_transferencia

    cuadre_existente = db.query(CuadreCajaDB).filter(CuadreCajaDB.fecha == fecha_ini).first() if fecha_ini == fecha_fin else None

    return {
        "fecha_desde": fecha_ini.strftime("%Y-%m-%d"),
        "fecha_hasta": fecha_fin.strftime("%Y-%m-%d"),
        "base_inicial": float(base_inicial),
        "ventas_efectivo": float(ventas_efectivo),
        "ventas_transferencia": float(ventas_transferencia),
        "abonos_efectivo": float(abonos_efectivo),
        "abonos_transferencia": float(abonos_transferencia),
        "recogidas": float(recogidas),
        "compras_efectivo": float(compras_efectivo),
        "compras_credito": float(compras_credito),
        "gastos_empresa_efectivo": float(gastos_empresa_efectivo),
        "gastos_empresa_transferencia": float(gastos_empresa_transferencia),
        "gastos_personal_efectivo": float(gastos_personal_efectivo),
        "viaticos": float(total_viaticos),
        "efectivo_esperado": float(efectivo_esperado),
        "transferencia_esperada": float(transferencia_esperada),
        "efectivo_contado": float(cuadre_existente.efectivo_contado) if cuadre_existente else 0,
        "transferencia_contada": float(cuadre_existente.transferencia_contada) if cuadre_existente else 0,
        "diferencia": float(cuadre_existente.diferencia) if cuadre_existente else 0,
        "diferencia_transferencia": float(cuadre_existente.diferencia_transferencia) if cuadre_existente else 0,
        "observacion": cuadre_existente.observacion if cuadre_existente else "",
        "ya_registrado": cuadre_existente is not None,
    }


class CuadreCajaRequest(BaseModel):
    desde: str
    hasta: str
    efectivo_contado: float
    transferencia_contada: float = 0
    observacion: Optional[str] = None


@app.post("/api/v1/finanzas/cuadre")
def guardar_cuadre_caja(
    data: CuadreCajaRequest,
    db: Session = Depends(get_db),
    current_user: UsuarioDB = Depends(get_current_user),
):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")

    fecha_ini = datetime.strptime(data.desde, "%Y-%m-%d").date()
    fecha_fin = datetime.strptime(data.hasta, "%Y-%m-%d").date()
    inicio = datetime.combine(fecha_ini, datetime.min.time())
    fin = datetime.combine(fecha_fin, datetime.max.time())

    ventas = db.query(VentaDB).filter(
        VentaDB.fecha >= inicio, VentaDB.fecha <= fin,
        VentaDB.estado_entrega.notin_(["NOVEDAD", "ANULADA"]),
    ).all()
    ventas_efectivo = sum((Decimal(str(v.total)) for v in ventas if v.tipo_pago == "EFECTIVO"), Decimal("0"))
    ventas_transferencia = sum((Decimal(str(v.total)) for v in ventas if v.tipo_pago == "TRANSFERENCIA"), Decimal("0"))

    abonos = db.query(AbonoClienteDB).filter(
        AbonoClienteDB.fecha >= inicio, AbonoClienteDB.fecha <= fin
    ).all()
    abonos_efectivo = sum((Decimal(str(a.monto)) for a in abonos if a.metodo_pago == "EFECTIVO"), Decimal("0"))
    abonos_transferencia = sum((Decimal(str(a.monto)) for a in abonos if a.metodo_pago == "TRANSFERENCIA"), Decimal("0"))

    recogidas = db.query(func.sum(RecogidaDB.monto)).filter(
        RecogidaDB.estado == "CONFIRMADA",
        RecogidaDB.fecha_confirmacion >= inicio, RecogidaDB.fecha_confirmacion <= fin,
    ).scalar() or 0

    compras = db.query(CompraDB).filter(CompraDB.fecha >= inicio, CompraDB.fecha <= fin).all()
    compras_efectivo = sum((Decimal(str(c.total)) for c in compras if c.tipo_pago == "EFECTIVO"), Decimal("0"))
    compras_credito = sum((Decimal(str(c.total)) for c in compras if c.tipo_pago == "CREDITO"), Decimal("0"))

    gastos = db.query(GastoDB).filter(
        GastoDB.fecha >= inicio, GastoDB.fecha <= fin,
        GastoDB.aprobado == True,
    ).all()
    gastos_empresa_efectivo = sum((Decimal(str(g.monto)) for g in gastos if g.origen == "EMPRESA" and g.metodo_pago == "EFECTIVO"), Decimal("0"))
    gastos_empresa_transferencia = sum((Decimal(str(g.monto)) for g in gastos if g.origen == "EMPRESA" and g.metodo_pago == "TRANSFERENCIA"), Decimal("0"))
    gastos_personal_efectivo = sum((Decimal(str(g.monto)) for g in gastos if g.origen == "PERSONAL" and g.metodo_pago == "EFECTIVO"), Decimal("0"))

    viaticos = db.query(ViaticoDB).filter(ViaticoDB.fecha >= inicio, ViaticoDB.fecha <= fin).all()
    total_viaticos = sum((Decimal(str(v.monto_entregado)) for v in viaticos), Decimal("0"))

    cuadre_anterior = db.query(CuadreCajaDB).filter(
        CuadreCajaDB.fecha < fecha_ini
    ).order_by(CuadreCajaDB.fecha.desc()).first()
    base_inicial = Decimal(str(cuadre_anterior.efectivo_contado)) if cuadre_anterior else Decimal("0")

    efectivo_esperado = (
        base_inicial + ventas_efectivo + abonos_efectivo + Decimal(str(recogidas))
        - compras_efectivo - gastos_empresa_efectivo - gastos_personal_efectivo - total_viaticos
    )
    transferencia_esperada = ventas_transferencia + abonos_transferencia - gastos_empresa_transferencia

    diferencia = Decimal(str(data.efectivo_contado)) - efectivo_esperado
    diferencia_transferencia = Decimal(str(data.transferencia_contada)) - transferencia_esperada

    existente = db.query(CuadreCajaDB).filter(CuadreCajaDB.fecha == fecha_ini).first()
    cuadre = existente if existente else CuadreCajaDB(fecha=fecha_ini)
    if not existente:
        db.add(cuadre)

    cuadre.base_inicial = base_inicial
    cuadre.ventas_efectivo = ventas_efectivo
    cuadre.ventas_transferencia = ventas_transferencia
    cuadre.abonos_efectivo = abonos_efectivo
    cuadre.abonos_transferencia = abonos_transferencia
    cuadre.recogidas = recogidas
    cuadre.compras_efectivo = compras_efectivo
    cuadre.compras_credito = compras_credito
    cuadre.gastos_empresa_efectivo = gastos_empresa_efectivo
    cuadre.gastos_empresa_transferencia = gastos_empresa_transferencia
    cuadre.gastos_personal_efectivo = gastos_personal_efectivo
    cuadre.viaticos = total_viaticos
    cuadre.efectivo_esperado = efectivo_esperado
    cuadre.efectivo_contado = Decimal(str(data.efectivo_contado))
    cuadre.diferencia = diferencia
    cuadre.transferencia_esperada = transferencia_esperada
    cuadre.transferencia_contada = Decimal(str(data.transferencia_contada))
    cuadre.diferencia_transferencia = diferencia_transferencia
    cuadre.observacion = data.observacion
    cuadre.usuario_id = current_user.id

    db.commit()
    return {
        "status": "success",
        "efectivo_esperado": float(efectivo_esperado),
        "efectivo_contado": float(data.efectivo_contado),
        "diferencia": float(diferencia),
        "transferencia_esperada": float(transferencia_esperada),
        "transferencia_contada": float(data.transferencia_contada),
        "diferencia_transferencia": float(diferencia_transferencia),
    }
    
@app.post("/api/v1/finanzas/cuadre")
def guardar_cuadre_caja(data: CuadreCajaRequest, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")

    fecha_obj = datetime.strptime(data.fecha, "%Y-%m-%d").date()
    inicio = datetime.combine(fecha_obj, datetime.min.time())
    fin = datetime.combine(fecha_obj, datetime.max.time())

    # Recalcular para no confiar en lo que llegue del cliente
    ventas = db.query(VentaDB).filter(
        VentaDB.fecha >= inicio, VentaDB.fecha <= fin,
        VentaDB.estado_entrega.notin_(["NOVEDAD", "ANULADA"]),
    ).all()
    ventas_efectivo = sum((Decimal(str(v.total)) for v in ventas if v.tipo_pago == "EFECTIVO"), Decimal("0"))
    ventas_transferencia = sum((Decimal(str(v.total)) for v in ventas if v.tipo_pago == "TRANSFERENCIA"), Decimal("0"))

    abonos = db.query(AbonoClienteDB).filter(AbonoClienteDB.fecha >= inicio, AbonoClienteDB.fecha <= fin).all()
    abonos_efectivo = sum((Decimal(str(a.monto)) for a in abonos if a.metodo_pago == "EFECTIVO"), Decimal("0"))
    abonos_transferencia = sum((Decimal(str(a.monto)) for a in abonos if a.metodo_pago == "TRANSFERENCIA"), Decimal("0"))

    recogidas = db.query(func.sum(RecogidaDB.monto)).filter(
        RecogidaDB.estado == "CONFIRMADA",
        RecogidaDB.fecha_confirmacion >= inicio, RecogidaDB.fecha_confirmacion <= fin,
    ).scalar() or 0

    compras = db.query(CompraDB).filter(CompraDB.fecha >= inicio, CompraDB.fecha <= fin).all()
    compras_efectivo = sum((Decimal(str(c.total)) for c in compras if c.tipo_pago == "EFECTIVO"), Decimal("0"))
    compras_credito = sum((Decimal(str(c.total)) for c in compras if c.tipo_pago == "CREDITO"), Decimal("0"))

    gastos = db.query(GastoDB).filter(
        GastoDB.fecha >= inicio, GastoDB.fecha <= fin,
        GastoDB.aprobado == True,
    ).all()
    gastos_empresa_efectivo = sum((Decimal(str(g.monto)) for g in gastos if g.origen == "EMPRESA" and g.metodo_pago == "EFECTIVO"), Decimal("0"))
    gastos_empresa_transferencia = sum((Decimal(str(g.monto)) for g in gastos if g.origen == "EMPRESA" and g.metodo_pago == "TRANSFERENCIA"), Decimal("0"))
    gastos_personal_efectivo = sum((Decimal(str(g.monto)) for g in gastos if g.origen == "PERSONAL" and g.metodo_pago == "EFECTIVO"), Decimal("0"))

    viaticos = db.query(ViaticoDB).filter(ViaticoDB.fecha >= inicio, ViaticoDB.fecha <= fin).all()
    total_viaticos = sum((Decimal(str(v.monto_entregado)) for v in viaticos), Decimal("0"))

    cuadre_anterior = db.query(CuadreCajaDB).filter(CuadreCajaDB.fecha < fecha_obj).order_by(CuadreCajaDB.fecha.desc()).first()
    base_inicial = Decimal(str(cuadre_anterior.efectivo_contado)) if cuadre_anterior else Decimal("0")

    efectivo_esperado = (
        base_inicial + ventas_efectivo + abonos_efectivo + Decimal(str(recogidas))
        - compras_efectivo - gastos_empresa_efectivo - gastos_personal_efectivo - total_viaticos
    )
    transferencia_esperada = ventas_transferencia + abonos_transferencia - gastos_empresa_transferencia

    diferencia = Decimal(str(data.efectivo_contado)) - efectivo_esperado
    diferencia_transferencia = Decimal(str(data.transferencia_contada)) - transferencia_esperada

    existente = db.query(CuadreCajaDB).filter(CuadreCajaDB.fecha == fecha_obj).first()
    if existente:
        cuadre = existente
    else:
        cuadre = CuadreCajaDB(fecha=fecha_obj)
        db.add(cuadre)

    cuadre.base_inicial = base_inicial
    cuadre.ventas_efectivo = ventas_efectivo
    cuadre.ventas_transferencia = ventas_transferencia
    cuadre.abonos_efectivo = abonos_efectivo
    cuadre.abonos_transferencia = abonos_transferencia
    cuadre.recogidas = recogidas
    cuadre.compras_efectivo = compras_efectivo
    cuadre.compras_credito = compras_credito
    cuadre.gastos_empresa_efectivo = gastos_empresa_efectivo
    cuadre.gastos_empresa_transferencia = gastos_empresa_transferencia
    cuadre.gastos_personal_efectivo = gastos_personal_efectivo
    cuadre.viaticos = total_viaticos
    cuadre.efectivo_esperado = efectivo_esperado
    cuadre.efectivo_contado = Decimal(str(data.efectivo_contado))
    cuadre.diferencia = diferencia
    cuadre.transferencia_esperada = transferencia_esperada
    cuadre.transferencia_contada = Decimal(str(data.transferencia_contada))
    cuadre.diferencia_transferencia = diferencia_transferencia
    cuadre.observacion = data.observacion
    cuadre.usuario_id = current_user.id

    db.commit()
    return {
        "status": "success",
        "efectivo_esperado": float(efectivo_esperado),
        "efectivo_contado": float(data.efectivo_contado),
        "diferencia": float(diferencia),
        "transferencia_esperada": float(transferencia_esperada),
        "transferencia_contada": float(data.transferencia_contada),
        "diferencia_transferencia": float(diferencia_transferencia),
    }


@app.get("/api/v1/finanzas/cuadres")
def listar_cuadres_caja(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    cuadres = db.query(CuadreCajaDB).order_by(CuadreCajaDB.fecha.desc()).limit(30).all()
    return [{
        "id": c.id,
        "fecha": c.fecha.strftime("%Y-%m-%d"),
        "efectivo_esperado": float(c.efectivo_esperado),
        "efectivo_contado": float(c.efectivo_contado),
        "diferencia": float(c.diferencia),
        "transferencia_esperada": float(c.transferencia_esperada),
        "transferencia_contada": float(c.transferencia_contada),
        "diferencia_transferencia": float(c.diferencia_transferencia),
        "observacion": c.observacion,
    } for c in cuadres]


@app.get("/api/v1/liquidacion/{mensajero_id}")
def liquidacion_mensajero(mensajero_id: int, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    inicio_utc, fin_utc = _rango_hoy_utc()

    ventas = db.query(VentaDB).filter(
        VentaDB.mensajero_id == mensajero_id,
        VentaDB.fecha >= inicio_utc, VentaDB.fecha < fin_utc,
        VentaDB.estado_entrega.notin_(["NOVEDAD", "ANULADA"]),
    ).all()
    total_efectivo = sum((Decimal(str(v.total)) for v in ventas if v.tipo_pago == "EFECTIVO"), Decimal("0"))
    total_transferencia = sum((Decimal(str(v.total)) for v in ventas if v.tipo_pago == "TRANSFERENCIA"), Decimal("0"))
    total_credito = sum((Decimal(str(v.total)) for v in ventas if v.tipo_pago == "CREDITO"), Decimal("0"))

    # 1. Viáticos ACTIVOS del usuario
    viaticos_activos = db.query(ViaticoDB).filter(
        ViaticoDB.usuario_id == mensajero_id,
        ViaticoDB.estado == "ACTIVO"
    ).all()
    total_viatico = sum((Decimal(str(v.monto_entregado)) for v in viaticos_activos), Decimal("0"))
    viatico_ids = [v.id for v in viaticos_activos]

    # 2. Gastos APROBADOS que pertenecen a esos viáticos activos
    if viatico_ids:
        gastos_viatico = db.query(GastoDB).filter(
            GastoDB.viatico_id.in_(viatico_ids),
            GastoDB.aprobado == True
        ).all()
    else:
        gastos_viatico = []
    total_gastos_viatico = sum((Decimal(str(g.monto)) for g in gastos_viatico), Decimal("0"))
    sobrante_viatico = total_viatico - total_gastos_viatico

    # 3. Gastos APROBADOS del día SIN viático (gastos directos)
    gastos_sin_viatico = db.query(GastoDB).filter(
        GastoDB.mensajero_id == mensajero_id,
        GastoDB.fecha >= inicio_utc, GastoDB.fecha < fin_utc,
        GastoDB.aprobado == True,
        GastoDB.viatico_id.is_(None)
    ).all()
    total_gastos_sin_viatico = sum((Decimal(str(g.monto)) for g in gastos_sin_viatico), Decimal("0"))

    # 4. Recogidas/adelantos confirmados de hoy
    recogidas = db.query(func.sum(RecogidaDB.monto)).filter(
        RecogidaDB.mensajero_id == mensajero_id,
        RecogidaDB.estado == "CONFIRMADA",
        RecogidaDB.fecha_creacion >= inicio_utc, RecogidaDB.fecha_creacion < fin_utc,
    ).scalar() or 0

    # Total a entregar = efectivo ventas + sobrante viático - gastos sin viático - recogidas
    total_a_entregar = total_efectivo + sobrante_viatico - total_gastos_sin_viatico - Decimal(str(recogidas))

    return {
        "mensajero_id": mensajero_id,
        "total_ventas": len(ventas),
        "efectivo": float(total_efectivo),
        "transferencia": float(total_transferencia),
        "credito": float(total_credito),
        "viatico_entregado": float(total_viatico),
        "gastos_viatico": float(total_gastos_viatico),
        "sobrante_viatico": float(sobrante_viatico),
        "gastos_sin_viatico": float(total_gastos_sin_viatico),
        "gastos": float(total_gastos_viatico + total_gastos_sin_viatico),
        "total_a_liquidar": float(total_a_entregar),
        "recogido": float(recogidas)
    }

@app.get("/api/v1/mensajero/pedidos")
def listar_pedidos_mensajero(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "MENSAJERO":
        raise HTTPException(403, "Solo mensajeros")
    pedidos = db.query(VentaDB).filter(
        VentaDB.mensajero_id == current_user.id,
        VentaDB.estado_entrega == "PENDIENTE",
    ).order_by(VentaDB.fecha.desc()).all()
    
    resultado = []
    for v in pedidos:
        cliente = db.query(ClienteDB).filter(ClienteDB.id == v.cliente_id).first()
        pipeta = db.query(TipoPipetaDB).filter(TipoPipetaDB.id == v.tipo_pipeta_id).first()
        resultado.append({
            "id": v.id, 
            "fecha": v.fecha.strftime("%Y-%m-%d %H:%M"),
            "cliente": cliente.nombre if cliente else "Cliente Ocasional",
            "direccion": cliente.direccion if cliente and cliente.direccion else "Sin dirección",
            "barrio": cliente.barrio if cliente and cliente.barrio else "",
            # "telefono": ... <--- ELIMINADO
            "pipeta": pipeta.codigo if pipeta else "N/A",
            "cantidad": v.cantidad, 
            "cantidad_recibe": 0 if v.es_venta_cilindro else (v.cantidad_recibe or 0),
            "total": float(v.total),
            "tipo_pago": v.tipo_pago,
            "es_venta_mayorista": v.es_venta_mayorista,
            "es_venta_ruta": v.es_venta_ruta,
            "observacion_pedido": v.observacion_pedido,
            "es_venta_cilindro": v.es_venta_cilindro,
            "precio_cilindro": float(v.precio_cilindro) if v.precio_cilindro else 0,
            "precio_unitario": float(v.precio_unitario),
        })
    return resultado

@app.get("/api/v1/mensajero/historial")
def historial_mensajero(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "MENSAJERO":
        raise HTTPException(403, "Solo mensajeros")
    
    pedidos = db.query(VentaDB).filter(
        VentaDB.mensajero_id == current_user.id,
        VentaDB.estado_entrega != "PENDIENTE"
    ).order_by(VentaDB.fecha.desc()).limit(50).all()
    
    resultado = []
    for v in pedidos:
        cliente = db.query(ClienteDB).filter(ClienteDB.id == v.cliente_id).first()
        pipeta = db.query(TipoPipetaDB).filter(TipoPipetaDB.id == v.tipo_pipeta_id).first()
        pipeta_rec = db.query(TipoPipetaDB).filter(TipoPipetaDB.id == v.tipo_pipeta_recibe_id).first()
        resultado.append({
            "id": v.id,
            "fecha": v.fecha.strftime("%Y-%m-%d %H:%M"),
            "cliente": cliente.nombre if cliente else "Cliente Ocasional",
            "direccion": cliente.direccion if cliente and cliente.direccion else "Sin dirección",
            "pipeta": pipeta.codigo if pipeta else "N/A",
            "cantidad": v.cantidad,
            "total": float(v.total),
            "tipo_pago": v.tipo_pago,
            "estado_entrega": v.estado_entrega,
            "es_venta_ruta": v.es_venta_ruta,
            "cantidad_recibe": 0 if v.es_venta_cilindro else (v.cantidad_recibe or 0),
            "pipeta_recibe": pipeta_rec.codigo if pipeta_rec else None,
            "es_venta_cilindro": v.es_venta_cilindro,
            "precio_unitario": float(v.precio_unitario),
            "precio_cilindro": float(v.precio_cilindro) if v.precio_cilindro else 0,
            "es_venta_mayorista": v.es_venta_mayorista,
        })
    return resultado

@app.post("/api/v1/mensajero/entregar/{venta_id}")
async def marcar_entrega(
    venta_id: int,
    se_entrego: bool = Form(...),
    recibe_vacio: bool = Form(False),
    tipo_pipeta_recibe_id: Optional[int] = Form(None),
    cantidad_recibe: int = Form(0),
    foto_entrega: UploadFile = File(None),
    foto_comprobante: UploadFile = File(None),
    tipo_pago: Optional[str] = Form(None),
    db: Session = Depends(get_db),
    current_user: UsuarioDB = Depends(get_current_user),
):
    if current_user.rol != "MENSAJERO":
        raise HTTPException(403, "Solo mensajeros")
    venta = db.query(VentaDB).filter(VentaDB.id == venta_id).first()
    if not venta:
        raise HTTPException(404, "Venta no encontrada")
    if venta.mensajero_id != current_user.id:
        raise HTTPException(403, "Esta venta no está asignada a ti")
    if venta.estado_entrega != "PENDIENTE":
        raise HTTPException(400, "Esta venta ya fue procesada")

    ruta_foto = _save_upload(foto_entrega, "entrega") if foto_entrega else None
    ruta_comprobante = _save_upload(foto_comprobante, "comprobante") if foto_comprobante else None

    # Si es venta mayorista, solo marcar entregado sin preguntar vacíos
    if venta.es_venta_mayorista:
        venta.estado_entrega = "ENTREGADO"
        venta.fecha_entrega = datetime.utcnow()
        if ruta_foto:
            venta.foto_entrega = ruta_foto
        if ruta_comprobante:
            venta.foto_comprobante = ruta_comprobante
        db.commit()
        _liberar_si_sin_pendientes(db, current_user.id)
        db.commit()
        return {"status": "success", "mensaje": "Venta mayorista marcada como entregada"}

    # Si es venta mayorista o venta de cilindro: marcar entregado directo sin validar vacío
    if venta.es_venta_mayorista or venta.es_venta_cilindro:
        if ruta_foto:
            venta.foto_entrega = ruta_foto
        if ruta_comprobante:
            venta.foto_comprobante = ruta_comprobante
        venta.estado_entrega = "ENTREGADO"
        venta.fecha_entrega = datetime.utcnow()
        db.commit()
        _liberar_si_sin_pendientes(db, current_user.id)
        db.commit()
        return {"status": "success", "mensaje": "Entrega registrada"}

    if se_entrego:
        if tipo_pago:
            venta.tipo_pago = tipo_pago.upper()

        # Si el pago es TRANSFERENCIA, la foto del comprobante es obligatoria
        if venta.tipo_pago == "TRANSFERENCIA" and not ruta_comprobante:
            raise HTTPException(400, "Debes subir la foto del comprobante de la transferencia")

        
        if recibe_vacio and tipo_pipeta_recibe_id and cantidad_recibe > 0:
            venta.tipo_pipeta_recibe_id = tipo_pipeta_recibe_id
            venta.cantidad_recibe = cantidad_recibe

            inv = db.query(InventarioDB).filter(
                InventarioDB.ubicacion_id == venta.ubicacion_id,
                InventarioDB.tipo_pipeta_id == tipo_pipeta_recibe_id,
            ).with_for_update().first()
            if inv:
                inv.cantidad_vacios += cantidad_recibe
            else:
                db.add(InventarioDB(
                    ubicacion_id=venta.ubicacion_id,
                    tipo_pipeta_id=tipo_pipeta_recibe_id,
                    cantidad_vacios=cantidad_recibe,
                    cantidad_llenos=0,
                ))
            venta.estado_entrega = "ENTREGADO"
        else:
            if venta.cantidad_recibe and venta.cantidad_recibe > 0:
                venta.estado_entrega = "NOVEDAD_VACIO"
            else:
                venta.estado_entrega = "ENTREGADO"

        if ruta_foto:
            venta.foto_entrega = ruta_foto
        if ruta_comprobante:
            venta.foto_comprobante = ruta_comprobante
        venta.fecha_entrega = datetime.utcnow()
    else:
        if not ruta_foto:
            raise HTTPException(400, "La foto es obligatoria para reportar una novedad")
        venta.estado_entrega = "NOVEDAD"
        venta.foto_novedad = ruta_foto

        inv = db.query(InventarioDB).filter(
            InventarioDB.ubicacion_id == venta.ubicacion_id,
            InventarioDB.tipo_pipeta_id == venta.tipo_pipeta_id,
        ).with_for_update().first()
        if inv:
            inv.cantidad_llenos += venta.cantidad
        else:
            inv = InventarioDB(
                ubicacion_id=venta.ubicacion_id, tipo_pipeta_id=venta.tipo_pipeta_id,
                cantidad_llenos=venta.cantidad, cantidad_vacios=0,
            )
            db.add(inv)
        _audit(db, venta.ubicacion_id, venta.tipo_pipeta_id, venta.cantidad, 0, "NOVEDAD", venta.id, current_user.id)

        if venta.tipo_pago == "CREDITO" and venta.cliente_id:
            cliente = db.query(ClienteDB).filter(ClienteDB.id == venta.cliente_id).first()
            if cliente:
                cliente.saldo_cartera = Decimal(str(cliente.saldo_cartera)) - Decimal(str(venta.total))
                if cliente.saldo_cartera < 0:
                    cliente.saldo_cartera = Decimal("0")



    db.commit()
    _liberar_si_sin_pendientes(db, current_user.id)
    db.commit()
    return {"status": "success", "mensaje": "Entrega registrada" if se_entrego else "Novedad registrada"}


@app.post("/api/v1/ventas/{venta_id}/reasignar")
def reasignar_venta(venta_id: int, data: ReasignarRequest, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    venta = db.query(VentaDB).filter(VentaDB.id == venta_id).first()
    if not venta:
        raise HTTPException(404, "Venta no encontrada")
    if venta.estado_entrega not in ("NOVEDAD", "PENDIENTE"):
        raise HTTPException(400, f"No se puede reasignar en estado {venta.estado_entrega}")

    mensajero = db.query(UsuarioDB).filter(
        UsuarioDB.id == data.mensajero_id, UsuarioDB.rol == "MENSAJERO",
    ).first()
    if not mensajero:
        raise HTTPException(404, "Mensajero no encontrado")

    anterior_id = venta.mensajero_id

    # Si venía de NOVEDAD, hay que re-descontar stock y re-sumar cartera
    if venta.estado_entrega == "NOVEDAD":
        inv = db.query(InventarioDB).filter(
            InventarioDB.ubicacion_id == venta.ubicacion_id,
            InventarioDB.tipo_pipeta_id == venta.tipo_pipeta_id,
        ).with_for_update().first()
        if not inv or inv.cantidad_llenos < venta.cantidad:
            raise HTTPException(400, "Stock insuficiente para reasignar esta venta")
        inv.cantidad_llenos -= venta.cantidad
        _audit(db, venta.ubicacion_id, venta.tipo_pipeta_id, -venta.cantidad, 0, "REASIGNACION", venta.id, current_user.id)

        if venta.tipo_pago == "CREDITO" and venta.cliente_id:
            cliente = db.query(ClienteDB).filter(ClienteDB.id == venta.cliente_id).first()
            if cliente:
                cliente.saldo_cartera = Decimal(str(cliente.saldo_cartera)) + Decimal(str(venta.total))

    venta.mensajero_id = mensajero.id
    venta.estado_entrega = "PENDIENTE"
    mensajero.estado = "OCUPADO"

    if anterior_id and anterior_id != mensajero.id:
        _liberar_si_sin_pendientes(db, anterior_id)

    db.commit()
    return {"status": "success", "mensaje": f"Venta reasignada a {mensajero.username}"}

class AnularRequest(BaseModel):
    motivo: str

@app.post("/api/v1/ventas/{venta_id}/anular")
def anular_venta(venta_id: int, data: AnularRequest, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    venta = db.query(VentaDB).filter(VentaDB.id == venta_id).first()
    if not venta:
        raise HTTPException(404, "Venta no encontrada")
    if venta.estado_entrega == "ANULADA":
        raise HTTPException(400, "Ya está anulada")
    if venta.estado_entrega == "ENTREGADO":
        raise HTTPException(400, "No se puede anular una venta ya entregada")

    if venta.estado_entrega == "PENDIENTE":
        _devolver_stock_de_venta(db, venta, current_user.id, "ANULACION")
        if venta.tipo_pago == "CREDITO" and venta.cliente_id:
            cliente = db.query(ClienteDB).filter(ClienteDB.id == venta.cliente_id).first()
            if cliente:
                cliente.saldo_cartera = Decimal(str(cliente.saldo_cartera)) - Decimal(str(venta.total))
                if cliente.saldo_cartera < 0:
                    cliente.saldo_cartera = Decimal("0")

    venta.estado_entrega = "ANULADA"
    venta.motivo_anulacion = data.motivo  # <-- Guardamos el motivo
    _liberar_si_sin_pendientes(db, venta.mensajero_id)
    db.commit()
    return {"status": "success", "mensaje": "Venta anulada"}

@app.put("/api/v1/usuarios/{usuario_id}/estado")
def cambiar_estado(usuario_id: int, data: EstadoUpdate, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    user = db.query(UsuarioDB).filter(UsuarioDB.id == usuario_id).first()
    if not user:
        raise HTTPException(404, "Usuario no encontrado")
    user.estado = data.estado.upper()
    db.commit()
    return {"status": "success", "mensaje": "Estado actualizado"}

@app.get("/api/v1/clientes/{cliente_id}/historial")
def historial_cliente(cliente_id: int, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    cliente = db.query(ClienteDB).filter(ClienteDB.id == cliente_id).first()
    if not cliente:
        raise HTTPException(404, "Cliente no encontrado")
    
    ventas = db.query(VentaDB).filter(
        VentaDB.cliente_id == cliente_id,
        VentaDB.estado_entrega != "ANULADA"
    ).order_by(VentaDB.fecha.desc()).limit(50).all()
    
    historial = []
    for v in ventas:
        pipeta = db.query(TipoPipetaDB).filter(TipoPipetaDB.id == v.tipo_pipeta_id).first()
        pipeta_rec = db.query(TipoPipetaDB).filter(TipoPipetaDB.id == v.tipo_pipeta_recibe_id).first()
        historial.append({
            "fecha": v.fecha.strftime("%Y-%m-%d %H:%M"),
            "pipeta": pipeta.codigo if pipeta else "N/A",
            "cantidad": v.cantidad,
            "total": float(v.total),
            "tipo_pago": v.tipo_pago,
            "estado_entrega": v.estado_entrega,
            "cantidad_recibe": v.cantidad_recibe,
            "pipeta_recibe": pipeta_rec.codigo if pipeta_rec else None,
            "es_venta_ruta": v.es_venta_ruta,
            "es_venta_cilindro": v.es_venta_cilindro,
            "precio_unitario": float(v.precio_unitario),
            "precio_cilindro": float(v.precio_cilindro) if v.precio_cilindro else 0,
        })
        
    return {
        "cliente": cliente.nombre,
        "direccion": cliente.direccion,
        "barrio": cliente.barrio,
        "telefono": cliente.telefono,
        "observaciones": cliente.observaciones,
        "saldo_cartera": float(cliente.saldo_cartera or 0),
        "historial_ventas": historial,
    }


@app.get("/")
def read_root():
    return FileResponse("web/index.html")

# ============================================
# RECOGIDAS DE DINERO (MENSAJERO A ADMIN)
# ============================================
class RecogidaCreate(BaseModel):
    monto: float

@app.post("/api/v1/mensajero/recogidas")
def crear_recogida(data: RecogidaCreate, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "MENSAJERO": raise HTTPException(403, "Solo mensajeros")
    if data.monto <= 0: raise HTTPException(400, "El monto debe ser mayor a 0")
    
    nueva = RecogidaDB(mensajero_id=current_user.id, monto=data.monto)
    db.add(nueva); db.commit(); db.refresh(nueva)
    return {"status": "success", "mensaje": "Solicitud enviada. El admin debe confirmar la recepción."}

@app.get("/api/v1/mensajero/recogidas")
def listar_recogidas_mensajero(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "MENSAJERO": raise HTTPException(403, "Solo mensajeros")
    recogidas = db.query(RecogidaDB).filter(RecogidaDB.mensajero_id == current_user.id).order_by(RecogidaDB.fecha_creacion.desc()).all()
    return [{"id": r.id, "monto": float(r.monto), "estado": r.estado, "fecha": r.fecha_creacion.strftime("%Y-%m-%d %H:%M")} for r in recogidas]

@app.get("/api/v1/admin/recogidas/pendientes")
def listar_recogidas_pendientes(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN": raise HTTPException(403, "Solo admin")
    recogidas = db.query(RecogidaDB).filter(RecogidaDB.estado == "PENDIENTE").all()
    resultado = []
    for r in recogidas:
        mensajero = db.query(UsuarioDB).filter(UsuarioDB.id == r.mensajero_id).first()
        resultado.append({"id": r.id, "monto": float(r.monto), "fecha": r.fecha_creacion.strftime("%H:%M"), "mensajero": mensajero.username if mensajero else "N/A"})
    return resultado

@app.post("/api/v1/admin/recogidas/{recogida_id}/confirmar")
def confirmar_recogida(recogida_id: int, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN": raise HTTPException(403, "Solo admin")
    r = db.query(RecogidaDB).filter(RecogidaDB.id == recogida_id).first()
    if not r: raise HTTPException(404, "Recogida no encontrada")
    if r.estado == "CONFIRMADA": raise HTTPException(400, "Ya fue confirmada")
    
    r.estado = "CONFIRMADA"
    r.admin_id = current_user.id
    r.fecha_confirmacion = datetime.utcnow()
    db.commit()
    return {"status": "success", "mensaje": "Recogida confirmada y recibo generado"}

class UsuarioUpdate(BaseModel):
    telefono: Optional[str] = None
    direccion: Optional[str] = None
    notas: Optional[str] = None
    ubicacion_id: Optional[int] = None

@app.put("/api/v1/usuarios/{usuario_id}/perfil")
def actualizar_perfil(usuario_id: int, data: UsuarioUpdate, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN": raise HTTPException(403, "Solo admin")
    user = db.query(UsuarioDB).filter(UsuarioDB.id == usuario_id).first()
    if not user: raise HTTPException(404, "Usuario no encontrado")
    
    user.telefono = data.telefono
    user.direccion = data.direccion
    user.notas = data.notas
    user.ubicacion_id = data.ubicacion_id 
    db.commit()
    return {"status": "success", "mensaje": "Perfil actualizado"}

class PasswordReset(BaseModel):
    nueva_password: str

@app.put("/api/v1/usuarios/{usuario_id}/reset-password")
def resetear_password(usuario_id: int, data: PasswordReset, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN": 
        raise HTTPException(403, "Solo el admin puede cambiar contraseñas")
    
    user = db.query(UsuarioDB).filter(UsuarioDB.id == usuario_id).first()
    if not user: 
        raise HTTPException(404, "Usuario no encontrado")
        
    if len(data.nueva_password) < 6:
        raise HTTPException(400, "La contraseña debe tener al menos 6 caracteres")
        
    user.hashed_password = get_password_hash(data.nueva_password)
    db.commit()
    return {"status": "success", "mensaje": f"Contraseña de {user.username} actualizada"}

@app.put("/api/v1/gastos/{gasto_id}/aprobar")
def aprobar_gasto(gasto_id: int, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    
    gasto = db.query(GastoDB).filter(GastoDB.id == gasto_id).first()
    if not gasto:
        raise HTTPException(404, "Gasto no encontrado")
        
    gasto.aprobado = True
    db.commit()
    return {"status": "success", "mensaje": "Gasto aprobado exitosamente"}

class ProgramacionItem(BaseModel):
    tipo_pipeta_id: int
    cantidad: int
    precio_unitario: Optional[float] = 0
    tipo_pago: Optional[str] = "EFECTIVO"

class ProgramacionRequest(BaseModel):
    distribuidor_id: int
    fecha_carga: str
    detalles: List[ProgramacionItem]

@app.post("/api/v1/rutas/programar")
def programar_ruta(data: ProgramacionRequest, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN": raise HTTPException(403, "Solo admin")
    
    fecha = datetime.strptime(data.fecha_carga, "%Y-%m-%d").date()
    
    # Limpiamos si ya había una programación para ese distribuidor ese día (para evitar duplicados)
    db.query(ProgramacionRutaDB).filter(
        ProgramacionRutaDB.distribuidor_id == data.distribuidor_id,
        ProgramacionRutaDB.fecha_carga == fecha
    ).delete()

    for item in data.detalles:
        if item.cantidad > 0:
            nueva = ProgramacionRutaDB(
                distribuidor_id=data.distribuidor_id,
                tipo_pipeta_id=item.tipo_pipeta_id,
                cantidad=item.cantidad,
                fecha_carga=fecha,
                precio_unitario=item.precio_unitario or 0,
                tipo_pago=item.tipo_pago or "EFECTIVO"
            )
            db.add(nueva)
    db.commit()
    return {"status": "success", "mensaje": "Ruta programada exitosamente"}

@app.get("/api/v1/bodeguero/carga/{fecha}")
def ver_carga_bodeguero(fecha: str, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    fecha_obj = datetime.strptime(fecha, "%Y-%m-%d").date()
    
    # Traemos toda la programación de ese día con los datos del cliente y la pipeta
    resultados = db.query(ProgramacionRutaDB, ClienteDB, TipoPipetaDB).join(
        ClienteDB, ProgramacionRutaDB.distribuidor_id == ClienteDB.id
    ).join(
        TipoPipetaDB, ProgramacionRutaDB.tipo_pipeta_id == TipoPipetaDB.id
       ).filter(
        ProgramacionRutaDB.fecha_carga == fecha_obj,
        ProgramacionRutaDB.estado == "PENDIENTE" # <--- ESTA ES LA LÍNEA NUEVA
    ).all()
    
    # Agrupamos por Distribuidor
    resumen = {}
    for prog, cliente, pipeta in resultados:
        nombre_cliente = cliente.nombre
        if nombre_cliente not in resumen:
            resumen[nombre_cliente] = {}
            
        codigo_pipeta = pipeta.codigo
        if codigo_pipeta not in resumen[nombre_cliente]:
            resumen[nombre_cliente][codigo_pipeta] = 0
            
        resumen[nombre_cliente][codigo_pipeta] += prog.cantidad
        
    # Formateamos la respuesta para Flutter
    respuesta = []
    for dist, pipetas in resumen.items():
        lista_pipetas = [{"codigo": k, "cantidad": v} for k, v in pipetas.items()]
        respuesta.append({
            "distribuidor": dist,
            "pipetas": lista_pipetas
        })
        
    return respuesta

from datetime import date # Asegúrate de tener esto importado arriba


class DespachoRutaRequest(BaseModel):
    carro_id: int
    distribuidor_nombre: str

@app.post("/api/v1/rutas/despachar/{fecha}")
def despachar_ruta(fecha: str, data: DespachoRutaRequest, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol not in ("ADMIN", "BODEGUERO"):
        raise HTTPException(403, "Solo admin o bodeguero pueden despachar")
    
    fecha_obj = datetime.strptime(fecha, "%Y-%m-%d").date()
    
    # Buscamos el ID del distribuidor por su nombre
    cliente = db.query(ClienteDB).filter(ClienteDB.nombre == data.distribuidor_nombre).first()
    if not cliente:
        raise HTTPException(400, "Distribuidor no encontrado")

    # Buscamos qué se programó para ese distribuidor en esa fecha
    programaciones = db.query(ProgramacionRutaDB).filter(
        ProgramacionRutaDB.distribuidor_id == cliente.id,
        ProgramacionRutaDB.fecha_carga == fecha_obj, 
        ProgramacionRutaDB.estado == "PENDIENTE"
    ).all()
    
    if not programaciones:
        raise HTTPException(400, "No hay cargues pendientes para este distribuidor en esta fecha")

    BODEGA_PRINCIPAL_ID = 1 
    
    for prog in programaciones:
        # Restar de la bodega principal
       inv_origen = db.query(InventarioDB).filter(
    InventarioDB.ubicacion_id == BODEGA_PRINCIPAL_ID,
    InventarioDB.tipo_pipeta_id == prog.tipo_pipeta_id
).with_for_update().first()
        
    if not inv_origen or inv_origen.cantidad_llenos < prog.cantidad:
            pipeta_info = db.query(TipoPipetaDB).filter(TipoPipetaDB.id == prog.tipo_pipeta_id).first()
            nombre_pipeta = pipeta_info.codigo if pipeta_info else f"ID {prog.tipo_pipeta_id}"
            raise HTTPException(400, f"No hay suficiente stock en bodega principal de la pipeta {nombre_pipeta}")
            
    inv_origen.cantidad_llenos -= prog.cantidad
        
        # Sumar al carro
    inv_destino = db.query(InventarioDB).filter(
            InventarioDB.ubicacion_id == data.carro_id,
            InventarioDB.tipo_pipeta_id == prog.tipo_pipeta_id
        ).with_for_update().first()
        
    if not inv_destino:
            inv_destino = InventarioDB(ubicacion_id=data.carro_id, tipo_pipeta_id=prog.tipo_pipeta_id, cantidad_llenos=0, cantidad_vacios=0)
            db.add(inv_destino)
            
    inv_destino.cantidad_llenos += prog.cantidad
        
        # Marcamos la programación como DESPACHADA
    prog.estado = "DESPACHADO"

    pipeta = db.query(TipoPipetaDB).filter(TipoPipetaDB.id == prog.tipo_pipeta_id).first()
    categoria = obtener_categoria(pipeta.codigo if pipeta else '')
    precio = float(prog.precio_unitario or 0)
    if precio == 0:
            marca = obtener_marca(pipeta.codigo if pipeta else '')
            precio = calcular_precio_marca(db, categoria, marca, "distribuidor") or 0

    total = precio * prog.cantidad
    tipo_pago = prog.tipo_pago or "EFECTIVO"

    if tipo_pago == "CREDITO":
            cliente = db.query(ClienteDB).filter(ClienteDB.id == prog.distribuidor_id).first()
            if cliente:
                cliente.saldo_cartera = Decimal(str(cliente.saldo_cartera)) + total
        
        # Determinar el conductor/ubicación
    conductor = db.query(UsuarioDB).filter(
            UsuarioDB.rol == "MENSAJERO",
            UsuarioDB.ubicacion_id == data.carro_id
        ).first()
        
    nueva_venta = VentaDB(
            cliente_id=prog.distribuidor_id,
            usuario_id=current_user.id,
            ubicacion_id=data.carro_id,
            tipo_pipeta_id=prog.tipo_pipeta_id,
            cantidad=prog.cantidad,
            precio_unitario=precio,
            total=total,
            tipo_pago=tipo_pago,
            es_venta_mayorista=True,
            mensajero_id=conductor.id if conductor else None,
            estado_entrega="PENDIENTE" if conductor else "ENTREGADO"
        )
    db.add(nueva_venta)
        
        
    db.commit()
    return {"status": "success", "mensaje": f"Inventario despachado a {cliente.nombre} en el carro correctamente"}

class RetornoItem(BaseModel):
    tipo_pipeta_id: int
    llenos_retorno: int = 0
    vacios_retorno: int = 0

class RetornoRequest(BaseModel):
    carro_id: int
    fecha_retorno: str
    detalles: List[RetornoItem]
    observacion: Optional[str] = None

@app.post("/api/v1/rutas/retorno")
def retorno_ruta(data: RetornoRequest, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol not in ("ADMIN", "BODEGUERO"): 
        raise HTTPException(403, "Solo admin o bodeguero")
    
    BODEGA_PRINCIPAL_ID = 1 

    for item in data.detalles:
        if item.llenos_retorno == 0 and item.vacios_retorno == 0:
            continue

        # 1. Quitar del camión
        inv_carro = db.query(InventarioDB).filter(
            InventarioDB.ubicacion_id == data.carro_id,
            InventarioDB.tipo_pipeta_id == item.tipo_pipeta_id
        ).with_for_update().first()

        if not inv_carro:
            inv_carro = InventarioDB(ubicacion_id=data.carro_id, tipo_pipeta_id=item.tipo_pipeta_id, cantidad_llenos=0, cantidad_vacios=0)
            db.add(inv_carro)
            db.flush()

        if inv_carro.cantidad_llenos < item.llenos_retorno:
            pipeta = db.query(TipoPipetaDB).filter(TipoPipetaDB.id == item.tipo_pipeta_id).first()
            nombre = pipeta.codigo if pipeta else f"ID {item.tipo_pipeta_id}"
            raise HTTPException(400, f"El camión no tiene suficientes {nombre} llenos para devolver. Stock actual: {inv_carro.cantidad_llenos}")
        
        inv_carro.cantidad_llenos -= item.llenos_retorno
        inv_carro.cantidad_vacios -= item.vacios_retorno

        # 2. Sumar a la Bodega Principal
        inv_bodega = db.query(InventarioDB).filter(
            InventarioDB.ubicacion_id == BODEGA_PRINCIPAL_ID,
            InventarioDB.tipo_pipeta_id == item.tipo_pipeta_id
        ).with_for_update().first()

        if not inv_bodega:
            inv_bodega = InventarioDB(ubicacion_id=BODEGA_PRINCIPAL_ID, tipo_pipeta_id=item.tipo_pipeta_id, cantidad_llenos=0, cantidad_vacios=0)
            db.add(inv_bodega)
            db.flush()

        inv_bodega.cantidad_llenos += item.llenos_retorno
        inv_bodega.cantidad_vacios += item.vacios_retorno

          # --- Cambiar estado usando la fecha de retorno ---
    fecha_ret = datetime.strptime(data.fecha_retorno, "%Y-%m-%d").date()
    programaciones_despachadas = db.query(ProgramacionRutaDB).filter(
        ProgramacionRutaDB.fecha_carga == fecha_ret,
        ProgramacionRutaDB.estado == "DESPACHADO"
    ).all()

    for prog in programaciones_despachadas:
        prog.estado = "RETORNADO"
    # --------------------------------------------------------

    # Guardar el cuadre del camión
    for item in data.detalles:
        if item.llenos_retorno == 0 and item.vacios_retorno == 0:
            continue
        tipo = db.query(TipoPipetaDB).filter(TipoPipetaDB.id == item.tipo_pipeta_id).first()
        inv_carro = db.query(InventarioDB).filter(
            InventarioDB.ubicacion_id == data.carro_id,
            InventarioDB.tipo_pipeta_id == item.tipo_pipeta_id
        ).first()
        esperado_llenos = inv_carro.cantidad_llenos if inv_carro else 0
        esperado_vacios = inv_carro.cantidad_vacios if inv_carro else 0
        db.add(CuadreCamionDB(
            fecha=datetime.strptime(data.fecha_retorno, "%Y-%m-%d").date(),
            carro_id=data.carro_id,
            tipo_pipeta_id=item.tipo_pipeta_id,
            salio=esperado_llenos + item.llenos_retorno,
            vendio_ruta=0,
            entrego_mayorista=0,
            esperado_llenos=esperado_llenos,
            real_llenos=item.llenos_retorno,
            esperado_vacios=esperado_vacios,
            real_vacios=item.vacios_retorno,
            diferencia_llenos=item.llenos_retorno - esperado_llenos,
            diferencia_vacios=item.vacios_retorno - esperado_vacios,
            observacion=data.observacion,
            usuario_id=current_user.id,
        ))

    db.commit()
    return {"status": "success", "mensaje": "Retorno de camión registrado correctamente"}
    
@app.get("/api/v1/rutas/despachadas/{fecha}")
def ver_rutas_despachadas(fecha: str, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    fecha_obj = datetime.strptime(fecha, "%Y-%m-%d").date()
    
    resultados = db.query(ProgramacionRutaDB, ClienteDB, TipoPipetaDB).join(
        ClienteDB, ProgramacionRutaDB.distribuidor_id == ClienteDB.id
    ).join(
        TipoPipetaDB, ProgramacionRutaDB.tipo_pipeta_id == TipoPipetaDB.id
    ).filter(
        ProgramacionRutaDB.fecha_carga == fecha_obj,
        ProgramacionRutaDB.estado == "DESPACHADO"
    ).all()
    
    resumen = {}
    for prog, cliente, pipeta in resultados:
        nombre_cliente = cliente.nombre
        if nombre_cliente not in resumen:
            resumen[nombre_cliente] = {}
            
        codigo_pipeta = pipeta.codigo
        if codigo_pipeta not in resumen[nombre_cliente]:
            resumen[nombre_cliente][codigo_pipeta] = 0
            
        resumen[nombre_cliente][codigo_pipeta] += prog.cantidad
        
    respuesta = []
    for dist, pipetas in resumen.items():
        lista_pipetas = [{"codigo": k, "cantidad": v} for k, v in pipetas.items()]
        respuesta.append({
            "distribuidor": dist,
            "pipetas": lista_pipetas
        })
        
    return respuesta

@app.post("/api/v1/mensajero/venta_ruta")
async def venta_ruta_mensajero(
    cliente_id: Optional[int] = Form(None),
    tipo_pago: str = Form(...),
    tipo_pipeta_entrega_id: int = Form(...),
    cantidad_entrega: int = Form(...),
    tipo_pipeta_recibe_id: Optional[int] = Form(None),
    cantidad_recibe: int = Form(0),
    precio_unitario: float = Form(...),
    precio_cilindro: float = Form(0),
    es_venta_cilindro: bool = Form(False),
    recibio_vacio_ruta: bool = Form(False),
    foto_comprobante: UploadFile = File(None),
    db: Session = Depends(get_db),
    current_user: UsuarioDB = Depends(get_current_user),
):
    if current_user.rol != "MENSAJERO":
        raise HTTPException(403, "Solo mensajeros/conductores")
    if not current_user.ubicacion_id:
        raise HTTPException(400, "El conductor no tiene vehículo/bodega asignada")
    if cantidad_entrega <= 0 or precio_unitario < 0:
        raise HTTPException(400, "Cantidades o precios inválidos")

    ubicacion_id = current_user.ubicacion_id

    # 1. Validar y descontar llenos del camión/bodega del conductor
    inv_entrega = db.query(InventarioDB).filter(
        InventarioDB.ubicacion_id == ubicacion_id,
        InventarioDB.tipo_pipeta_id == tipo_pipeta_entrega_id,
    ).with_for_update().first()
    if not inv_entrega or inv_entrega.cantidad_llenos < cantidad_entrega:
        pipeta = db.query(TipoPipetaDB).filter(TipoPipetaDB.id == tipo_pipeta_entrega_id).first()
        nombre = pipeta.codigo if pipeta else f"ID {tipo_pipeta_entrega_id}"
        raise HTTPException(400, f"Stock insuficiente en tu vehículo para {nombre}")

    inv_entrega.cantidad_llenos -= cantidad_entrega
    _audit(db, ubicacion_id, tipo_pipeta_entrega_id, -cantidad_entrega, 0, "VENTA_RUTA", None, current_user.id)

        # 2. Si recibió vacío o montó un vacío por venta, sumar al inventario del camión
    cantidad_vacios_sumar = 0
    if not es_venta_cilindro:
        if cantidad_recibe > 0:
            cantidad_vacios_sumar = cantidad_recibe
        elif recibio_vacio_ruta:
            cantidad_vacios_sumar = cantidad_entrega  # 1 vacío por cada pipeta vendida

    if cantidad_vacios_sumar > 0:
        pipeta_rec = tipo_pipeta_recibe_id or tipo_pipeta_entrega_id
        inv_rec = db.query(InventarioDB).filter(
            InventarioDB.ubicacion_id == ubicacion_id,
            InventarioDB.tipo_pipeta_id == pipeta_rec,
        ).with_for_update().first()
        if inv_rec:
            inv_rec.cantidad_vacios += cantidad_vacios_sumar
        else:
            db.add(InventarioDB(
                ubicacion_id=ubicacion_id,
                tipo_pipeta_id=pipeta_rec,
                cantidad_llenos=0,
                cantidad_vacios=cantidad_vacios_sumar,
            ))
        _audit(db, ubicacion_id, pipeta_rec, 0, cantidad_vacios_sumar, "RECIBE_VACIO_RUTA", None, current_user.id)

    # 3. Crear la venta como ENTREGADO
    total = (Decimal(str(cantidad_entrega)) * Decimal(str(precio_unitario))) + Decimal(str(precio_cilindro))
    ruta_foto = _save_upload(foto_comprobante, "comprobante") if foto_comprobante else None
    nueva_venta = VentaDB(
        cliente_id=cliente_id,
        usuario_id=current_user.id,
        ubicacion_id=ubicacion_id,
        tipo_pipeta_id=tipo_pipeta_entrega_id,
        tipo_pipeta_recibe_id=(tipo_pipeta_recibe_id or tipo_pipeta_entrega_id) if (not es_venta_cilindro and cantidad_recibe > 0) else None,
        cantidad=cantidad_entrega,
        cantidad_recibe=cantidad_recibe if not es_venta_cilindro else 0,
        precio_unitario=precio_unitario,
        precio_cilindro=precio_cilindro,
        total=total,
        tipo_pago=tipo_pago,
        es_venta_cilindro=es_venta_cilindro,
        es_venta_ruta=True,
        mensajero_id=current_user.id,
        estado_entrega="ENTREGADO",
        fecha_entrega=datetime.utcnow(),
        recibio_vacio_ruta=recibio_vacio_ruta,
        foto_comprobante=ruta_foto,
    )
    db.add(nueva_venta)
    db.flush()

    if tipo_pago == "CREDITO":
        if not cliente_id:
            raise HTTPException(400, "Una venta a crédito requiere un cliente registrado")
        cliente = db.query(ClienteDB).filter(ClienteDB.id == cliente_id).first()
        if cliente:
            cliente.saldo_cartera = Decimal(str(cliente.saldo_cartera)) + total

    db.commit()
    return {"status": "success", "mensaje": "Venta en ruta registrada y descontada del vehículo"}

def calcular_precio_matriz(db: Session, tipo_pipeta_id: int, tipo_venta: str = "cliente"):
    """
    Calcula el precio según la matriz vigente.
    tipo_venta: 'distribuidor', 'cliente' o 'ruta'
    """
    hoy = datetime.utcnow().date()
    precio = db.query(PrecioPipetaDB).filter(
        PrecioPipetaDB.tipo_pipeta_id == tipo_pipeta_id,
        PrecioPipetaDB.activo == True,
        PrecioPipetaDB.vigente_desde <= hoy,
        (PrecioPipetaDB.vigente_hasta == None) | (PrecioPipetaDB.vigente_hasta >= hoy)
    ).order_by(PrecioPipetaDB.fecha_creacion.desc()).first()

    if not precio:
        return None

    base = float(precio.precio_base or 0)
    if tipo_venta == "distribuidor":
        pct = float(precio.margen_distribuidor_porc or 0)
        fijo = float(precio.margen_distribuidor_fijo or 0)
    elif tipo_venta == "ruta":
        pct = float(precio.margen_ruta_porc or 0)
        fijo = float(precio.margen_ruta_fijo or 0)
    else:
        pct = float(precio.margen_cliente_porc or 0)
        fijo = float(precio.margen_cliente_fijo or 0)

    return round(base * (1 + pct / 100) + fijo, 2)

class PrecioPipetaCreate(BaseModel):
    tipo_pipeta_id: int
    precio_base: float
    margen_distribuidor_porc: Optional[float] = 0
    margen_distribuidor_fijo: Optional[float] = 0
    margen_cliente_porc: Optional[float] = 0
    margen_cliente_fijo: Optional[float] = 0
    margen_ruta_porc: Optional[float] = 0
    margen_ruta_fijo: Optional[float] = 0
    notas: Optional[str] = None

@app.get("/api/v1/precios/matriz")
def listar_matriz_precios(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    precios = db.query(PrecioCategoriaDB).filter(PrecioCategoriaDB.activo == True).all()
    resultado = []
    for p in precios:
        base = float(p.precio_base or 0)
        resultado.append({
            "id": p.id,
            "categoria": p.categoria,
            "precio_base": base,
            "margen_distribuidor_porc": float(p.margen_distribuidor_porc or 0),
            "margen_distribuidor_fijo": float(p.margen_distribuidor_fijo or 0),
            "margen_cliente_porc": float(p.margen_cliente_porc or 0),
            "margen_cliente_fijo": float(p.margen_cliente_fijo or 0),
            "margen_ruta_porc": float(p.margen_ruta_porc or 0),
            "margen_ruta_fijo": float(p.margen_ruta_fijo or 0),
            "precio_distribuidor": round(base * (1 + float(p.margen_distribuidor_porc or 0) / 100) + float(p.margen_distribuidor_fijo or 0), 2),
            "precio_cliente": round(base * (1 + float(p.margen_cliente_porc or 0) / 100) + float(p.margen_cliente_fijo or 0), 2),
            "precio_ruta": round(base * (1 + float(p.margen_ruta_porc or 0) / 100) + float(p.margen_ruta_fijo or 0), 2),
            "notas": p.notas,
        })
    return resultado

class PrecioCategoriaCreate(BaseModel):
    categoria: str
    precio_base: float
    margen_distribuidor_porc: Optional[float] = 0
    margen_distribuidor_fijo: Optional[float] = 0
    margen_cliente_porc: Optional[float] = 0
    margen_cliente_fijo: Optional[float] = 0
    margen_ruta_porc: Optional[float] = 0
    margen_ruta_fijo: Optional[float] = 0
    notas: Optional[str] = None

@app.post("/api/v1/precios/matriz")
def guardar_precio_matriz(data: PrecioCategoriaCreate, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    existente = db.query(PrecioCategoriaDB).filter(PrecioCategoriaDB.categoria == data.categoria).first()
    if existente:
        existente.precio_base = data.precio_base
        existente.margen_distribuidor_porc = data.margen_distribuidor_porc
        existente.margen_distribuidor_fijo = data.margen_distribuidor_fijo
        existente.margen_cliente_porc = data.margen_cliente_porc
        existente.margen_cliente_fijo = data.margen_cliente_fijo
        existente.margen_ruta_porc = data.margen_ruta_porc
        existente.margen_ruta_fijo = data.margen_ruta_fijo
        existente.notas = data.notas
        existente.activo = True
    else:
        db.add(PrecioCategoriaDB(
            categoria=data.categoria, precio_base=data.precio_base,
            margen_distribuidor_porc=data.margen_distribuidor_porc,
            margen_distribuidor_fijo=data.margen_distribuidor_fijo,
            margen_cliente_porc=data.margen_cliente_porc,
            margen_cliente_fijo=data.margen_cliente_fijo,
            margen_ruta_porc=data.margen_ruta_porc,
            margen_ruta_fijo=data.margen_ruta_fijo,
            activo=True, notas=data.notas,
        ))
    db.commit()
    return {"status": "success", "mensaje": "Precio de categoría actualizado"}

def obtener_categoria(codigo: str) -> str:
    match = re.search(r'(\d+)', codigo or '')
    return match.group(1) if match else 'OTRAS'

def calcular_precio_marca(db: Session, categoria: str, marca: str, tipo_venta: str = "cliente"):
    precio = db.query(PrecioCategoriaDB).filter(
        PrecioCategoriaDB.categoria == categoria,
        PrecioCategoriaDB.activo == True,
    ).order_by(PrecioCategoriaDB.fecha_creacion.desc()).first()
    if not precio:
        return None
    base = float(precio.precio_base or 0)
    if tipo_venta == "distribuidor":
        pct = float(precio.margen_distribuidor_porc or 0)
        fijo = float(precio.margen_distribuidor_fijo or 0)
    elif tipo_venta == "ruta":
        pct = float(precio.margen_ruta_porc or 0)
        fijo = float(precio.margen_ruta_fijo or 0)
    else:
        pct = float(precio.margen_cliente_porc or 0)
        fijo = float(precio.margen_cliente_fijo or 0)
    return round(base * (1 + pct / 100) + fijo, 2)



@app.get("/api/v1/precios/pipeta/{tipo_pipeta_id}")
def precio_para_pipeta(tipo_pipeta_id: int, tipo_venta: str = "cliente", db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    pipeta = db.query(TipoPipetaDB).filter(TipoPipetaDB.id == tipo_pipeta_id).first()
    if not pipeta:
        raise HTTPException(404, "Pipeta no encontrada")
    categoria = obtener_categoria(pipeta.codigo or '')
    marca = obtener_marca(pipeta.codigo or '')
    precio = calcular_precio_marca(db, categoria, marca, tipo_venta)
    return {"tipo_pipeta_id": tipo_pipeta_id, "categoria": categoria, "marca": marca, "precio": precio}


@app.get("/api/v1/rutas/cuadre/{fecha}/{carro_id}")
def cuadre_camion(fecha: str, carro_id: int, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    fecha_obj = datetime.strptime(fecha, "%Y-%m-%d").date()
    inicio = datetime.combine(fecha_obj, datetime.min.time())
    fin = datetime.combine(fecha_obj, datetime.max.time())

    tipos = db.query(TipoPipetaDB).all()
    resultado = []

    for t in tipos:
        # Salidas: programaciones despachadas hacia este carro (usa inventario actual + ventas como referencia)
        # Mejor: contar ventas mayoristas + ventas ruta + ventas normales asignadas a este carro en esa fecha
        salidas_mayor = db.query(func.sum(VentaDB.cantidad)).filter(
            VentaDB.ubicacion_id == carro_id,
            VentaDB.es_venta_mayorista == True,
            VentaDB.tipo_pipeta_id == t.id,
            VentaDB.fecha >= inicio, VentaDB.fecha <= fin
        ).scalar() or 0

        vendio_ruta = db.query(func.sum(VentaDB.cantidad)).filter(
            VentaDB.ubicacion_id == carro_id,
            VentaDB.es_venta_ruta == True,
            VentaDB.tipo_pipeta_id == t.id,
            VentaDB.fecha >= inicio, VentaDB.fecha <= fin
        ).scalar() or 0

        entrego_mayor = db.query(func.sum(VentaDB.cantidad)).filter(
            VentaDB.ubicacion_id == carro_id,
            VentaDB.es_venta_mayorista == True,
            VentaDB.estado_entrega == "ENTREGADO",
            VentaDB.tipo_pipeta_id == t.id,
            VentaDB.fecha >= inicio, VentaDB.fecha <= fin
        ).scalar() or 0

        # Vacíos esperados: los que salieron del carro (inventario actual + los que se sumaron por ventas)
        # Para simplificar, mostramos el inventario actual como "esperado"
        inv = db.query(InventarioDB).filter(
            InventarioDB.ubicacion_id == carro_id,
            InventarioDB.tipo_pipeta_id == t.id
        ).first()

        esperado_llenos = inv.cantidad_llenos if inv else 0
        esperado_vacios = inv.cantidad_vacios if inv else 0

        salio = salidas_mayor + vendio_ruta
        esperado_llenos_calc = max(salio - vendio_ruta - entrego_mayor, 0)

        resultado.append({
            "tipo_pipeta_id": t.id,
            "codigo": t.codigo,
            "salio": int(salio),
            "vendio_ruta": int(vendio_ruta),
            "entrego_mayorista": int(entrego_mayor),
            "esperado_llenos": int(esperado_llenos_calc),
            "esperado_vacios": int(esperado_vacios),
            "inventario_actual": {
                "llenos": inv.cantidad_llenos if inv else 0,
                "vacios": inv.cantidad_vacios if inv else 0,
            }
        })

    return resultado
@app.get("/api/v1/rutas/cuadres-diferencias")
def cuadres_diferencias(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    cuadres = db.query(CuadreCamionDB).filter(
        (CuadreCamionDB.diferencia_llenos != 0) | (CuadreCamionDB.diferencia_vacios != 0)
    ).order_by(CuadreCamionDB.fecha_creacion.desc()).limit(100).all()
    resultado = []
    for c in cuadres:
        pipeta = db.query(TipoPipetaDB).filter(TipoPipetaDB.id == c.tipo_pipeta_id).first()
        carro = db.query(UbicacionDB).filter(UbicacionDB.id == c.carro_id).first()
        resultado.append({
            "id": c.id,
            "fecha": c.fecha.strftime("%Y-%m-%d"),
            "carro": carro.codigo if carro else "N/A",
            "pipeta": pipeta.codigo if pipeta else "N/A",
            "esperado_llenos": c.esperado_llenos,
            "real_llenos": c.real_llenos,
            "diferencia_llenos": c.diferencia_llenos,
            "esperado_vacios": c.esperado_vacios,
            "real_vacios": c.real_vacios,
            "diferencia_vacios": c.diferencia_vacios,
            "observacion": c.observacion,
            "fecha_creacion": c.fecha_creacion.strftime("%Y-%m-%d %H:%M"),
        })
    return resultado


class ViaticoCreate(BaseModel):
    usuario_id: int
    monto_entregado: float
    observacion: Optional[str] = None

def _resumen_viatico(db: Session, v: ViaticoDB):
    usuario = db.query(UsuarioDB).filter(UsuarioDB.id == v.usuario_id).first()
    gastos = db.query(GastoDB).filter(GastoDB.viatico_id == v.id).order_by(GastoDB.fecha.desc()).all()
    total_gastado = sum((Decimal(str(g.monto)) for g in gastos if g.aprobado), Decimal("0"))
    total_pendiente = sum((Decimal(str(g.monto)) for g in gastos if not g.aprobado), Decimal("0"))
    sobrante = Decimal(str(v.monto_entregado)) - total_gastado
    return {
        "id": v.id,
        "usuario_id": v.usuario_id,
        "username": usuario.username if usuario else "N/A",
        "rol": usuario.rol if usuario else "N/A",
        "monto_entregado": float(v.monto_entregado),
        "total_gastado": float(total_gastado),
        "total_pendiente": float(total_pendiente),
        "sobrante": float(sobrante),
        "fecha": v.fecha.strftime("%Y-%m-%d %H:%M"),
        "estado": v.estado,
        "observacion": v.observacion,
        "gastos": [
            {
                "id": g.id,
                "descripcion": g.descripcion,
                "monto": float(g.monto),
                "fecha": g.fecha.strftime("%Y-%m-%d %H:%M"),
                "foto_recibo": g.foto_recibo,
                "aprobado": g.aprobado,
            }
            for g in gastos
        ],
    }

@app.post("/api/v1/viaticos")
def entregar_viatico(data: ViaticoCreate, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    if data.monto_entregado <= 0:
        raise HTTPException(400, "El monto debe ser mayor a 0")
    user = db.query(UsuarioDB).filter(UsuarioDB.id == data.usuario_id).first()
    if not user:
        raise HTTPException(404, "Usuario no encontrado")

    v = ViaticoDB(
        usuario_id=data.usuario_id,
        monto_entregado=Decimal(str(data.monto_entregado)),
        observacion=data.observacion,
        estado="ACTIVO"
    )
    db.add(v)
    db.commit()
    db.refresh(v)
    return {"status": "success", "mensaje": f"Viático entregado a {user.username}", "viatico_id": v.id}

@app.get("/api/v1/viaticos/resumen")
def resumen_viaticos_admin(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    viaticos = db.query(ViaticoDB).order_by(ViaticoDB.fecha.desc()).limit(100).all()
    return [_resumen_viatico(db, v) for v in viaticos]

@app.get("/api/v1/viaticos/mios")
def mis_viaticos(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    viaticos = db.query(ViaticoDB).filter(
        ViaticoDB.usuario_id == current_user.id
    ).order_by(ViaticoDB.fecha.desc()).limit(20).all()
    return [_resumen_viatico(db, v) for v in viaticos]

@app.post("/api/v1/viaticos/gastos")
async def registrar_gasto_viatico(
    descripcion: str = Form(...),
    monto: float = Form(...),
    viatico_id: Optional[int] = Form(None),
    foto_recibo: UploadFile = File(None),
    db: Session = Depends(get_db),
    current_user: UsuarioDB = Depends(get_current_user),
):
    if monto <= 0:
        raise HTTPException(400, "Monto inválido")

    # Si no mandan viatico_id, buscar el ACTIVO más reciente del usuario
    if viatico_id is None:
        v = db.query(ViaticoDB).filter(
            ViaticoDB.usuario_id == current_user.id,
            ViaticoDB.estado == "ACTIVO"
        ).order_by(ViaticoDB.fecha.desc()).first()
        if not v:
            raise HTTPException(400, "No tienes un viático activo asignado")
        viatico_id = v.id

    ruta_foto = _save_upload(foto_recibo, "viatico") if foto_recibo else None

    g = GastoDB(
        descripcion=descripcion.strip(),
        monto=Decimal(str(monto)),
        mensajero_id=current_user.id,
        viatico_id=viatico_id,
        foto_recibo=ruta_foto,
        aprobado=(current_user.rol == "ADMIN"), 
        origen="PERSONAL", # Admin aprueba directo; usuarios queda pendiente
    )
    db.add(g)
    db.commit()
    db.refresh(g)
    return {"status": "success", "mensaje": "Soporte de gasto guardado"}

@app.put("/api/v1/gastos/{gasto_id}/aprobar")
def aprobar_gasto(gasto_id: int, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    g = db.query(GastoDB).filter(GastoDB.id == gasto_id).first()
    if not g:
        raise HTTPException(404, "Gasto no encontrado")
    g.aprobado = True
    db.commit()
    return {"status": "success", "mensaje": "Gasto aprobado"}

@app.post("/api/v1/viaticos/{viatico_id}/liquidar")
def liquidar_viatico(viatico_id: int, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    v = db.query(ViaticoDB).filter(ViaticoDB.id == viatico_id).first()
    if not v:
        raise HTTPException(404, "Viático no encontrado")
    # Aprobar todos los gastos pendientes de ese viático
    pendientes = db.query(GastoDB).filter(GastoDB.viatico_id == v.id, GastoDB.aprobado == False).all()
    for g in pendientes:
        g.aprobado = True
    v.estado = "LIQUIDADO"
    v.fecha_liquidacion = datetime.utcnow()
    db.commit()
    return {"status": "success", "mensaje": "Viático liquidado"}

@app.post("/api/v1/liquidacion/{usuario_id}/confirmar")
def confirmar_liquidacion(usuario_id: int, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")

    viaticos_activos = db.query(ViaticoDB).filter(
        ViaticoDB.usuario_id == usuario_id,
        ViaticoDB.estado == "ACTIVO"
    ).all()

    ahora = datetime.utcnow()
    for v in viaticos_activos:
        pendientes = db.query(GastoDB).filter(
            GastoDB.viatico_id == v.id,
            GastoDB.aprobado == False
        ).all()
        for g in pendientes:
            g.aprobado = True
        v.estado = "LIQUIDADO"
        v.fecha_liquidacion = ahora

    db.commit()
    return {
        "status": "success",
        "mensaje": "Liquidación confirmada y viáticos cerrados",
        "viaticos_cerrados": len(viaticos_activos)
    }

class GastoEmpresaCreate(BaseModel):
    descripcion: str
    monto: float
    categoria: str = "OTROS"
    metodo_pago: str = "EFECTIVO"

@app.post("/api/v1/gastos-empresa")
async def crear_gasto_empresa(
    descripcion: str = Form(...),
    monto: float = Form(...),
    categoria: str = Form("OTROS"),
    metodo_pago: str = Form("EFECTIVO"),
    foto_recibo: UploadFile = File(None),
    db: Session = Depends(get_db),
    current_user: UsuarioDB = Depends(get_current_user),
):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    if monto <= 0:
        raise HTTPException(400, "Monto inválido")

    ruta_foto = _save_upload(foto_recibo, "empresa") if foto_recibo else None

    g = GastoDB(
        descripcion=descripcion.strip(),
        monto=Decimal(str(monto)),
        usuario_id=current_user.id,
        foto_recibo=ruta_foto,
        aprobado=True,
        origen="EMPRESA",
        categoria=categoria.upper(),
        metodo_pago=metodo_pago.upper(),
    )
    db.add(g)
    db.commit()
    db.refresh(g)
    return {"status": "success", "mensaje": "Gasto de empresa registrado", "id": g.id}

@app.get("/api/v1/gastos-empresa")
def listar_gastos_empresa(
    desde: Optional[str] = None,
    hasta: Optional[str] = None,
    db: Session = Depends(get_db),
    current_user: UsuarioDB = Depends(get_current_user),
):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")

    q = db.query(GastoDB).filter(GastoDB.origen == "EMPRESA")

    if desde:
        try:
            fecha_d = datetime.fromisoformat(desde)
            q = q.filter(GastoDB.fecha >= fecha_d)
        except ValueError:
            pass
    if hasta:
        try:
            fecha_h = datetime.fromisoformat(hasta) + timedelta(days=1)
            q = q.filter(GastoDB.fecha < fecha_h)
        except ValueError:
            pass

    gastos = q.order_by(GastoDB.fecha.desc()).limit(300).all()

    return [{
        "id": g.id,
        "descripcion": g.descripcion,
        "monto": float(g.monto),
        "categoria": g.categoria,
        "metodo_pago": g.metodo_pago,
        "fecha": g.fecha.strftime("%Y-%m-%d %H:%M"),
        "foto_recibo": g.foto_recibo,
    } for g in gastos]

class ProveedorCreate(BaseModel):
    nombre: str
    nit: Optional[str] = None
    telefono: Optional[str] = None
    contacto: Optional[str] = None
    direccion: Optional[str] = None
    notas: Optional[str] = None

@app.get("/api/v1/proveedores")
def listar_proveedores(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    proveedores = db.query(ProveedorDB).order_by(ProveedorDB.nombre.asc()).all()
    return [{
        "id": p.id, "nombre": p.nombre, "nit": p.nit, "telefono": p.telefono,
        "contacto": p.contacto, "direccion": p.direccion, "notas": p.notas
    } for p in proveedores]

@app.post("/api/v1/proveedores")
def crear_proveedor(data: ProveedorCreate, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    p = ProveedorDB(**data.dict())
    db.add(p); db.commit(); db.refresh(p)
    return {"status": "success", "id": p.id, "mensaje": "Proveedor creado"}

@app.put("/api/v1/proveedores/{proveedor_id}")
def editar_proveedor(proveedor_id: int, data: ProveedorCreate, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    p = db.query(ProveedorDB).filter(ProveedorDB.id == proveedor_id).first()
    if not p:
        raise HTTPException(404, "Proveedor no encontrado")
    for k, v in data.dict().items():
        setattr(p, k, v)
    db.commit()
    return {"status": "success", "mensaje": "Proveedor actualizado"}

@app.delete("/api/v1/proveedores/{proveedor_id}")
def eliminar_proveedor(proveedor_id: int, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    p = db.query(ProveedorDB).filter(ProveedorDB.id == proveedor_id).first()
    if not p:
        raise HTTPException(404, "Proveedor no encontrado")
    try:
        db.delete(p)
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(400, "No se puede eliminar: el proveedor tiene compras registradas")
    return {"status": "success", "mensaje": "Proveedor eliminado"}

class CompraDetalleIn(BaseModel):
    tipo_pipeta_id: int
    cantidad_llenos: int
    precio_unitario: float

class CompraCreate(BaseModel):
    proveedor_id: int
    ubicacion_id: int
    numero_factura: Optional[str] = None
    tipo_pago: str = "EFECTIVO"
    observacion: Optional[str] = None
    detalles: List[CompraDetalleIn]

@app.post("/api/v1/compras")
def registrar_compra(data: CompraCreate, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    if not data.detalles:
        raise HTTPException(400, "Debes agregar al menos una pipeta")

    total = sum((Decimal(str(d.cantidad_llenos)) * Decimal(str(d.precio_unitario)) for d in data.detalles), Decimal("0"))
    saldo = total if data.tipo_pago.upper() == "CREDITO" else Decimal("0")

    compra = CompraDB(
        proveedor_id=data.proveedor_id,
        ubicacion_id=data.ubicacion_id,
        numero_factura=data.numero_factura,
        tipo_pago=data.tipo_pago.upper(),
        total=total,
        saldo_pendiente=saldo,
        observacion=data.observacion,
        usuario_id=current_user.id
    )
    db.add(compra); db.flush()

    for d in data.detalles:
        if d.cantidad_llenos <= 0:
            continue
        subtotal = Decimal(str(d.cantidad_llenos)) * Decimal(str(d.precio_unitario))
        db.add(CompraDetalleDB(
            compra_id=compra.id,
            tipo_pipeta_id=d.tipo_pipeta_id,
            cantidad_llenos=d.cantidad_llenos,
            precio_unitario=Decimal(str(d.precio_unitario)),
            subtotal=subtotal
        ))
        inv = db.query(InventarioDB).filter(
            InventarioDB.ubicacion_id == data.ubicacion_id,
            InventarioDB.tipo_pipeta_id == d.tipo_pipeta_id
        ).with_for_update().first()
        if inv:
            inv.cantidad_llenos += d.cantidad_llenos
        else:
            db.add(InventarioDB(
                ubicacion_id=data.ubicacion_id,
                tipo_pipeta_id=d.tipo_pipeta_id,
                cantidad_llenos=d.cantidad_llenos,
                cantidad_vacios=0
            ))
        db.add(MovimientoInventarioDB(
            ubicacion_id=data.ubicacion_id,
            tipo_pipeta_id=d.tipo_pipeta_id,
            delta_llenos=d.cantidad_llenos,
            delta_vacios=0,
            tipo="COMPRA",
            referencia_id=compra.id,
            usuario_id=current_user.id
        ))

    db.commit()
    return {"status": "success", "mensaje": "Compra registrada e inventario actualizado", "compra_id": compra.id}

@app.get("/api/v1/compras")
def listar_compras(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    compras = db.query(CompraDB).order_by(CompraDB.fecha.desc()).limit(100).all()
    res = []
    for c in compras:
        prov = db.query(ProveedorDB).filter(ProveedorDB.id == c.proveedor_id).first()
        ubi = db.query(UbicacionDB).filter(UbicacionDB.id == c.ubicacion_id).first()
        res.append({
            "id": c.id,
            "proveedor": prov.nombre if prov else "N/A",
            "ubicacion": ubi.codigo if ubi else "N/A",
            "fecha": c.fecha.strftime("%Y-%m-%d %H:%M"),
            "numero_factura": c.numero_factura,
            "tipo_pago": c.tipo_pago,
            "total": float(c.total),
            "saldo_pendiente": float(c.saldo_pendiente),
            "observacion": c.observacion
        })
    return res
# ============================================
# CUADRE DE CAJA (RANGO)
# ============================================
class CuadreCajaRangoCreate(BaseModel):
    desde: str
    hasta: str
    efectivo_contado: float = 0
    transferencia_contada: float = 0
    observacion: Optional[str] = None

@app.get("/api/v1/finanzas/cuadre")
def obtener_cuadre_rango(
    desde: str,
    hasta: str,
    db: Session = Depends(get_db),
    current_user: UsuarioDB = Depends(get_current_user),
):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    try:
        d = datetime.strptime(desde, "%Y-%m-%d").date()
        h = datetime.strptime(hasta, "%Y-%m-%d").date()
    except ValueError:
        raise HTTPException(400, "Formato de fecha inválido (YYYY-MM-DD)")

    inicio = datetime.combine(d, datetime.min.time())
    fin = datetime.combine(h, datetime.max.time())

    # Ventas del rango (excluyendo anuladas y novedades)
    ventas = db.query(VentaDB).filter(
        VentaDB.fecha >= inicio, VentaDB.fecha <= fin,
        VentaDB.estado_entrega.notin_(["ANULADA", "NOVEDAD"]),
    ).all()

    ventas_efectivo = sum(float(v.total) for v in ventas if v.tipo_pago == "EFECTIVO")
    ventas_transferencia = sum(float(v.total) for v in ventas if v.tipo_pago == "TRANSFERENCIA")

    # Abonos del rango
    abonos = db.query(AbonoClienteDB).filter(
        AbonoClienteDB.fecha >= inicio, AbonoClienteDB.fecha <= fin,
    ).all()
    abonos_efectivo = sum(float(a.monto) for a in abonos if a.metodo_pago == "EFECTIVO")
    abonos_transferencia = sum(float(a.monto) for a in abonos if a.metodo_pago == "TRANSFERENCIA")

    # Compras del rango
    compras = db.query(CompraDB).filter(
        CompraDB.fecha >= inicio, CompraDB.fecha <= fin,
    ).all()
    compras_efectivo = sum(float(c.total) for c in compras if c.tipo_pago == "EFECTIVO")
    compras_credito = sum(float(c.total) for c in compras if c.tipo_pago == "CREDITO")

    # Gastos empresa
    gastos_emp = db.query(GastoDB).filter(
        GastoDB.fecha >= inicio, GastoDB.fecha <= fin,
        GastoDB.origen == "EMPRESA",
        GastoDB.aprobado == True,
    ).all()
    gastos_empresa_efectivo = sum(float(g.monto) for g in gastos_emp if (g.metodo_pago or "EFECTIVO") == "EFECTIVO")
    gastos_empresa_transferencia = sum(float(g.monto) for g in gastos_emp if (g.metodo_pago or "EFECTIVO") == "TRANSFERENCIA")

    # Gastos personales (viáticos) del rango
    gastos_pers = db.query(GastoDB).filter(
        GastoDB.fecha >= inicio, GastoDB.fecha <= fin,
        GastoDB.origen == "PERSONAL",
        GastoDB.aprobado == True,
    ).all()
    gastos_personal_efectivo = sum(float(g.monto) for g in gastos_pers)

    # Viáticos entregados en el rango
    viaticos = db.query(ViaticoDB).filter(
        ViaticoDB.fecha >= inicio, ViaticoDB.fecha <= fin,
    ).all()
    viaticos_total = sum(float(v.monto_entregado) for v in viaticos)

    efectivo_esperado = (
        ventas_efectivo + abonos_efectivo
        - compras_efectivo
        - gastos_empresa_efectivo
        - gastos_personal_efectivo
        - viaticos_total
    )
    transferencia_esperada = (
        ventas_transferencia + abonos_transferencia
        - gastos_empresa_transferencia
    )

    return {
        "desde": desde,
        "hasta": hasta,
        "ventas_efectivo": ventas_efectivo,
        "ventas_transferencia": ventas_transferencia,
        "abonos_efectivo": abonos_efectivo,
        "abonos_transferencia": abonos_transferencia,
        "compras_efectivo": compras_efectivo,
        "compras_credito": compras_credito,
        "gastos_empresa_efectivo": gastos_empresa_efectivo,
        "gastos_empresa_transferencia": gastos_empresa_transferencia,
        "gastos_personal_efectivo": gastos_personal_efectivo,
        "viaticos": viaticos_total,
        "efectivo_esperado": efectivo_esperado,
        "transferencia_esperada": transferencia_esperada,
    }

@app.post("/api/v1/finanzas/cuadre")
def guardar_cuadre_rango(
    data: CuadreCajaRangoCreate,
    db: Session = Depends(get_db),
    current_user: UsuarioDB = Depends(get_current_user),
):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")

    # Recalcular para guardar los esperados reales
    calc = obtener_cuadre_rango(data.desde, data.hasta, db, current_user)

    # Como CuadreCajaDB.fecha es unique y de un día, usamos el día "hasta"
    # (o podrías cambiar el modelo a rango; aquí lo dejamos simple)
    fecha_guardar = datetime.strptime(data.hasta, "%Y-%m-%d").date()

    existente = db.query(CuadreCajaDB).filter(CuadreCajaDB.fecha == fecha_guardar).first()
    if not existente:
        existente = CuadreCajaDB(fecha=fecha_guardar, usuario_id=current_user.id)
        db.add(existente)

    existente.ventas_efectivo = calc["ventas_efectivo"]
    existente.ventas_transferencia = calc["ventas_transferencia"]
    existente.abonos_efectivo = calc["abonos_efectivo"]
    existente.abonos_transferencia = calc["abonos_transferencia"]
    existente.compras_efectivo = calc["compras_efectivo"]
    existente.compras_credito = calc["compras_credito"]
    existente.gastos_empresa_efectivo = calc["gastos_empresa_efectivo"]
    existente.gastos_empresa_transferencia = calc["gastos_empresa_transferencia"]
    existente.gastos_personal_efectivo = calc["gastos_personal_efectivo"]
    existente.viaticos = calc["viaticos"]
    existente.efectivo_esperado = calc["efectivo_esperado"]
    existente.transferencia_esperada = calc["transferencia_esperada"]
    existente.efectivo_contado = data.efectivo_contado
    existente.transferencia_contada = data.transferencia_contada
    existente.diferencia = data.efectivo_contado - calc["efectivo_esperado"]
    existente.diferencia_transferencia = data.transferencia_contada - calc["transferencia_esperada"]
    existente.observacion = data.observacion
    db.commit()
    return {"status": "success", "mensaje": "Cuadre guardado", "id": existente.id}

@app.get("/api/v1/finanzas/cuadres")
def listar_cuadres(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    cuadres = db.query(CuadreCajaDB).order_by(CuadreCajaDB.fecha.desc()).limit(50).all()
    return [{
        "id": c.id,
        "fecha": c.fecha.strftime("%Y-%m-%d"),
        "efectivo_esperado": float(c.efectivo_esperado or 0),
        "efectivo_contado": float(c.efectivo_contado or 0),
        "diferencia": float(c.diferencia or 0),
        "transferencia_esperada": float(c.transferencia_esperada or 0),
        "transferencia_contada": float(c.transferencia_contada or 0),
        "diferencia_transferencia": float(c.diferencia_transferencia or 0),
        "observacion": c.observacion,
    } for c in cuadres]

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=int(os.getenv("PORT", 8000)))
