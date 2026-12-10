from fastapi import FastAPI, Depends, HTTPException, status, File, UploadFile, Form
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import OAuth2PasswordBearer, OAuth2PasswordRequestForm
from fastapi.staticfiles import StaticFiles
from fastapi.responses import FileResponse
from pydantic import BaseModel
from sqlalchemy import create_engine, Column, Integer, String, ForeignKey, Numeric, DateTime, Boolean, func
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
SQLALCHEMY_DATABASE_URL = os.getenv(
    "DATABASE_URL",
    "postgresql://postgres:7473@localhost:5432/gas_produccion",
)
engine = create_engine(SQLALCHEMY_DATABASE_URL)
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
    saldo_cartera = Column(Numeric(10, 2), default=0.0)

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

class GastoCreate(BaseModel):
    descripcion: str
    monto: float
    ubicacion_id: Optional[int] = None
    mensajero_id: Optional[int] = None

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

if not os.path.exists("uploads"):
    os.makedirs("uploads")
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
def listar_clientes(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
        return [{
        "id": c.id, "nombre": c.nombre, "telefono": c.telefono,
        "direccion": c.direccion, "saldo_cartera": float(c.saldo_cartera)
    } for c in db.query(ClienteDB).all()]

@app.post("/api/v1/clientes")
def crear_cliente(data: ClienteCreate, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    if not data.nombre.strip():
        raise HTTPException(400, "Nombre requerido")
    nuevo = ClienteDB(nombre=data.nombre.strip(), telefono=data.telefono, direccion=data.direccion)
    db.add(nuevo); db.commit(); db.refresh(nuevo)
    return {
        "id": nuevo.id, "nombre": nuevo.nombre, "telefono": nuevo.telefono,
        "direccion": nuevo.direccion, "saldo_cartera": float(nuevo.saldo_cartera)
    }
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
    es_venta_cilindro: bool = Form(False),
    hora_programada: Optional[str] = Form(None),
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

    total = Decimal(str(cantidad_entrega)) * Decimal(str(precio_unitario))
    
    nueva_venta = VentaDB(
        cliente_id=cliente_id,
        usuario_id=current_user.id,
        tipo_pipeta_id=tipo_pipeta_entrega_id,
        tipo_pipeta_recibe_id=tipo_pipeta_recibe_id,
        cantidad=cantidad_entrega,
        cantidad_recibe=cantidad_recibe,
        precio_unitario=precio_unitario,
        total=total,
        tipo_pago=tipo_pago,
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
    inv_entrega = db.query(InventarioDB).filter(InventarioDB.ubicacion_id == venta.ubicacion_id, InventarioDB.tipo_pipeta_id == venta.tipo_pipeta_id).first()
    if not inv_entrega or inv_entrega.cantidad_llenos < venta.cantidad:
        raise HTTPException(400, f"Stock insuficiente en la bodega asignada para este pedido")
    inv_entrega.cantidad_llenos -= venta.cantidad

    if not venta.es_venta_cilindro and venta.tipo_pipeta_recibe_id and venta.cantidad_recibe > 0:
        inv_recibe = db.query(InventarioDB).filter(InventarioDB.ubicacion_id == venta.ubicacion_id, InventarioDB.tipo_pipeta_id == venta.tipo_pipeta_recibe_id).first()
        if not inv_recibe:
            inv_recibe = InventarioDB(ubicacion_id=venta.ubicacion_id, tipo_pipeta_id=venta.tipo_pipeta_recibe_id, cantidad_llenos=0, cantidad_vacios=0)
            db.add(inv_recibe)
            db.flush()
        inv_recibe.cantidad_vacios += venta.cantidad_recibe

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
        ).first()
        if not inv_o or inv_o.cantidad_llenos < item.llenos_entregados:
            raise HTTPException(400, f"Stock de llenos insuficiente en origen para pipeta {item.tipo_pipeta_id}")
        if inv_o.cantidad_vacios < item.vacios_recibidos:
            raise HTTPException(400, f"Stock de vacíos insuficiente en origen para pipeta {item.tipo_pipeta_id}")

        inv_o.cantidad_llenos -= item.llenos_entregados
        inv_o.cantidad_vacios -= item.vacios_recibidos

        inv_d = db.query(InventarioDB).filter(
            InventarioDB.ubicacion_id == data.ubicacion_destino_id,
            InventarioDB.tipo_pipeta_id == item.tipo_pipeta_id,
        ).first()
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
    ).first()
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
            "cliente": cliente.nombre if cliente else "Sin cliente",
            "mensajero": mensajero.username if mensajero else "N/A",
            "pipeta": pipeta.codigo if pipeta else "N/A",
            "cantidad": v.cantidad, "total": float(v.total),
            "tipo_pago": v.tipo_pago, "es_venta_cilindro": v.es_venta_cilindro,
            "foto_comprobante": v.foto_comprobante, "foto_entrega": v.foto_entrega,
            "estado_entrega": v.estado_entrega, "foto_novedad": v.foto_novedad,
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
    cliente.saldo_cartera = Decimal(str(cliente.saldo_cartera)) - Decimal(str(data.monto))
    if cliente.saldo_cartera < 0:
        cliente.saldo_cartera = Decimal("0")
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
        foto_recibo=ruta_foto # <--- Guardamos la ruta
    )
    db.add(nuevo); db.commit()
    return {"status": "success", "mensaje": "Gasto registrado exitosamente"}

@app.get("/api/v1/finanzas")
def obtener_finanzas(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    
    # Filtro base para ventas válidas (que no estén anuladas ni en novedad)
    ventas_validas = db.query(VentaDB).filter(VentaDB.estado_entrega.notin_(["NOVEDAD", "ANULADA"]))

    total_ventas = sum((Decimal(str(v.total)) for v in ventas_validas), Decimal("0"))
    total_efectivo = sum((Decimal(str(v.total)) for v in ventas_validas if v.tipo_pago == "EFECTIVO"), Decimal("0"))
    total_transferencia = sum((Decimal(str(v.total)) for v in ventas_validas if v.tipo_pago == "TRANSFERENCIA"), Decimal("0"))
    total_credito = sum((Decimal(str(v.total)) for v in ventas_validas if v.tipo_pago == "CREDITO"), Decimal("0"))

    total_gastos = db.query(func.sum(GastoDB.monto)).scalar() or 0
    balance = total_ventas - Decimal(str(total_gastos))

    gastos_db = db.query(GastoDB).order_by(GastoDB.fecha.desc()).limit(50).all()
    historial_gastos = []
    for g in gastos_db:
        # Buscamos quién lo registró y a quién se le asignó
        usuario = db.query(UsuarioDB).filter(UsuarioDB.id == g.usuario_id).first()
        mensajero = db.query(UsuarioDB).filter(UsuarioDB.id == g.mensajero_id).first()
        
        historial_gastos.append({
            "id": g.id, 
            "descripcion": g.descripcion, 
            "monto": float(g.monto),
            "fecha": g.fecha.strftime("%Y-%m-%d %H:%M"),
            "foto_recibo": g.foto_recibo,
            "registrado_por": usuario.username if usuario else "Admin",
            "asignado_a": mensajero.username if mensajero else "Oficina"
        })

    return {
        "ingresos": float(total_ventas), 
        "egresos": float(total_gastos),
        "balance": float(balance), 
        "efectivo": float(total_efectivo),
        "transferencia": float(total_transferencia),
        "credito": float(total_credito),
        "historial_gastos": historial_gastos,
    }

@app.get("/api/v1/liquidacion/{mensajero_id}")
def liquidacion_mensajero(mensajero_id: int, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    inicio_utc, fin_utc = _rango_hoy_utc()

    ventas = db.query(VentaDB).filter(
        VentaDB.mensajero_id == mensajero_id,
        VentaDB.fecha >= inicio_utc, VentaDB.fecha < fin_utc,
        VentaDB.estado_entrega.notin_(["NOVEDAD", "ANULADA"]),
    ).all()
    total_efectivo = sum(Decimal(str(v.total)) for v in ventas if v.tipo_pago == "EFECTIVO")
    total_transferencia = sum(Decimal(str(v.total)) for v in ventas if v.tipo_pago == "TRANSFERENCIA")
    total_credito = sum(Decimal(str(v.total)) for v in ventas if v.tipo_pago == "CREDITO")

    gastos = db.query(GastoDB).filter(
        GastoDB.mensajero_id == mensajero_id,
        GastoDB.fecha >= inicio_utc, GastoDB.fecha < fin_utc,
    ).all()
    total_gastos = sum(Decimal(str(g.monto)) for g in gastos)

    total_a_entregar = total_efectivo - total_gastos

    # Restar las recogidas confirmadas de hoy
    recogidas = db.query(func.sum(RecogidaDB.monto)).filter(
        RecogidaDB.mensajero_id == mensajero_id,
        RecogidaDB.estado == "CONFIRMADA",
        RecogidaDB.fecha_creacion >= inicio_utc, RecogidaDB.fecha_creacion < fin_utc,
    ).scalar() or 0

    total_a_entregar -= Decimal(str(recogidas))

    return {
        "mensajero_id": mensajero_id,
        "total_ventas": len(ventas),
        "efectivo": float(total_efectivo),
        "transferencia": float(total_transferencia),
        "credito": float(total_credito),
        "gastos": float(total_gastos),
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
            "cliente": cliente.nombre if cliente else "Sin cliente",
            "direccion": cliente.direccion if cliente and cliente.direccion else "Sin dirección",
            "telefono": cliente.telefono if cliente and cliente.telefono else "N/A",
            "pipeta": pipeta.codigo if pipeta else "N/A",
            "cantidad": v.cantidad, "total": float(v.total),
            "tipo_pago": v.tipo_pago,
        })
    return resultado

@app.get("/api/v1/mensajero/historial")
def historial_mensajero(db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "MENSAJERO":
        raise HTTPException(403, "Solo mensajeros")
    
    # Traemos los últimos 50 pedidos que NO estén pendientes
    pedidos = db.query(VentaDB).filter(
        VentaDB.mensajero_id == current_user.id,
        VentaDB.estado_entrega != "PENDIENTE"
    ).order_by(VentaDB.fecha.desc()).limit(50).all()
    
    resultado = []
    for v in pedidos:
        cliente = db.query(ClienteDB).filter(ClienteDB.id == v.cliente_id).first()
        pipeta = db.query(TipoPipetaDB).filter(TipoPipetaDB.id == v.tipo_pipeta_id).first()
        resultado.append({
            "id": v.id, "fecha": v.fecha.strftime("%Y-%m-%d %H:%M"),
            "cliente": cliente.nombre if cliente else "Sin cliente",
            "direccion": cliente.direccion if cliente and cliente.direccion else "Sin dirección",
            "pipeta": pipeta.codigo if pipeta else "N/A",
            "cantidad": v.cantidad, "total": float(v.total),
            "tipo_pago": v.tipo_pago,
            "estado_entrega": v.estado_entrega,
        })
    return resultado


@app.post("/api/v1/mensajero/entregar/{venta_id}")
async def marcar_entrega(
    venta_id: int,
    se_entrego: bool = Form(...),
    foto_entrega: UploadFile = File(None),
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

    ruta_foto = _save_upload(foto_entrega, "entrega")

    if se_entrego:
        venta.estado_entrega = "ENTREGADO"
        if ruta_foto:
            venta.foto_entrega = ruta_foto
    else:
        if not ruta_foto:
            raise HTTPException(400, "La foto es obligatoria para reportar una novedad")
        venta.estado_entrega = "NOVEDAD"
        venta.foto_novedad = ruta_foto

        # Devolver stock a la bodega de origen
        inv = db.query(InventarioDB).filter(
            InventarioDB.ubicacion_id == venta.ubicacion_id,
            InventarioDB.tipo_pipeta_id == venta.tipo_pipeta_id,
        ).first()
        if inv:
            inv.cantidad_llenos += venta.cantidad
        else:
            inv = InventarioDB(
                ubicacion_id=venta.ubicacion_id, tipo_pipeta_id=venta.tipo_pipeta_id,
                cantidad_llenos=venta.cantidad, cantidad_vacios=0,
            )
            db.add(inv)
        _audit(db, venta.ubicacion_id, venta.tipo_pipeta_id, venta.cantidad, 0, "NOVEDAD", venta.id, current_user.id)

        # Ajustar cartera si era crédito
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
        ).first()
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

@app.post("/api/v1/ventas/{venta_id}/anular")
def anular_venta(venta_id: int, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN":
        raise HTTPException(403, "Solo admin")
    venta = db.query(VentaDB).filter(VentaDB.id == venta_id).first()
    if not venta:
        raise HTTPException(404, "Venta no encontrada")
    if venta.estado_entrega == "ANULADA":
        raise HTTPException(400, "Ya está anulada")
    if venta.estado_entrega == "ENTREGADO":
        raise HTTPException(400, "No se puede anular una venta ya entregada")

    # Solo devolvemos stock si aún no se había devuelto (PENDIENTE)
    if venta.estado_entrega == "PENDIENTE":
        inv = db.query(InventarioDB).filter(
            InventarioDB.ubicacion_id == venta.ubicacion_id,
            InventarioDB.tipo_pipeta_id == venta.tipo_pipeta_id,
        ).first()
        if inv:
            inv.cantidad_llenos += venta.cantidad
        _audit(db, venta.ubicacion_id, venta.tipo_pipeta_id, venta.cantidad, 0, "ANULACION", venta.id, current_user.id)

        if venta.tipo_pago == "CREDITO" and venta.cliente_id:
            cliente = db.query(ClienteDB).filter(ClienteDB.id == venta.cliente_id).first()
            if cliente:
                cliente.saldo_cartera = Decimal(str(cliente.saldo_cartera)) - Decimal(str(venta.total))
                if cliente.saldo_cartera < 0:
                    cliente.saldo_cartera = Decimal("0")

    venta.estado_entrega = "ANULADA"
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
    ventas = db.query(VentaDB).filter(VentaDB.cliente_id == cliente_id).order_by(VentaDB.fecha.desc()).limit(20).all()
    historial = []
    for v in ventas:
        pipeta = db.query(TipoPipetaDB).filter(TipoPipetaDB.id == v.tipo_pipeta_id).first()
        historial.append({
            "fecha": v.fecha.strftime("%Y-%m-%d %H:%M"),
            "pipeta": pipeta.codigo if pipeta else "N/A",
            "cantidad": v.cantidad, "total": float(v.total),
            "tipo_pago": v.tipo_pago, "estado_entrega": v.estado_entrega,
        })
    return {
        "cliente": cliente.nombre, "direccion": cliente.direccion,
        "telefono": cliente.telefono, "saldo_cartera": float(cliente.saldo_cartera),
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

@app.put("/api/v1/usuarios/{usuario_id}/perfil")
def actualizar_perfil(usuario_id: int, data: UsuarioUpdate, db: Session = Depends(get_db), current_user: UsuarioDB = Depends(get_current_user)):
    if current_user.rol != "ADMIN": raise HTTPException(403, "Solo admin")
    user = db.query(UsuarioDB).filter(UsuarioDB.id == usuario_id).first()
    if not user: raise HTTPException(404, "Usuario no encontrado")
    
    user.telefono = data.telefono
    user.direccion = data.direccion
    user.notas = data.notas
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


# Static files al final
app.mount("/", StaticFiles(directory="web", html=True), name="web")
