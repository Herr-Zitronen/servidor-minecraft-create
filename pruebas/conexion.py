"""Inicia sesión como un cliente 1.21.1 sin cuenta y comprueba que el servidor pide cifrado (online-mode)."""
import socket
import struct
import sys
import uuid


def varint(n):
    out = b""
    while True:
        b, n = n & 0x7F, n >> 7
        out += bytes([b | (0x80 if n else 0)])
        if not n:
            return out


def texto(s):
    return varint(len(s.encode())) + s.encode()


def paquete(ident, datos):
    cuerpo = varint(ident) + datos
    return varint(len(cuerpo)) + cuerpo


def leer_varint(s):
    n = i = 0
    while True:
        b = s.recv(1)
        if not b:
            raise SystemExit("El servidor cerró la conexión")
        n |= (b[0] & 0x7F) << (7 * i)
        i += 1
        if not b[0] & 0x80:
            return n


host, puerto = sys.argv[1], int(sys.argv[2])
with socket.create_connection((host, puerto), timeout=20) as s:
    s.sendall(paquete(0, varint(767) + texto(host) + struct.pack(">H", puerto) + varint(2)))
    s.sendall(paquete(0, texto("PruebaCI") + uuid.uuid4().bytes))
    leer_varint(s)
    ident = leer_varint(s)
print("Respuesta de inicio de sesión:", ident, "(1 = pide verificar la cuenta)")
sys.exit(0 if ident == 1 else 1)
