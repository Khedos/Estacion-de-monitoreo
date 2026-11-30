# Estación de monitoreo (simulado con USB)

Programa de consola en MASM x86 de 32 bits con Irvine32. Espera a que se conecte una memoria USB, detecta su letra de unidad, lee mediciones simuladas de temperatura y guarda los resultados en la misma memoria.

## Datos generales

| | |
|---|---|
| **Materia** | Lenguajes de Interfaz (SCC-1014) |
| **Unidad** | Unidad 4. Programación de dispositivos |
| **Alumno** | Luciano Ivan Villa Zuñiga |
| **Horario** | 8:00 am - 9:00 am |
| **Docente** | Dr. José Luis Medina Jiménez |
| **Institución** | Tecnológico Nacional de México Campus Culiacán |

## Contenido

| Archivo | Qué es |
|---|---|
| `proyecto-estacion-monitoreo.sln` | Solución de Visual Studio |
| `proyecto-estacion-monitoreo/main.asm` | Código fuente completo |
| `usb/sensor.ini` | Perfil de la sesión (se copia a la raíz de la USB) |
| `usb/lecturas.csv` | Temperaturas simuladas (se copia a la raíz de la USB) |
| `usb/resultados.csv` | Archivo generado por el programa en la sesión de la demostración |
| `Reporte.pdf` | Reporte del proyecto: objetivo, funcionamiento, implementación, pruebas y conclusiones |

## Cómo usarlo

1. Copia `sensor.ini` y `lecturas.csv` de la carpeta `usb/` a la **raíz** de la memoria USB.
2. Abre `proyecto-estacion-monitoreo.sln` en Visual Studio 2022, selecciona **Debug** y **x86** y compila (Irvine32 en `C:\Irvine`).
3. Ejecuta con **Ctrl+F5** con la memoria desconectada. Debe aparecer `Esperando memoria USB...`.
4. Conecta la memoria. El proceso inicia solo, sin presionar ninguna tecla.
5. Al terminar aparece `Proceso terminado. Puede retirar la USB.` y en la memoria queda `resultados.csv`.
6. Retira la memoria: el programa vuelve a esperar. Para cerrarlo, cierra la ventana de la consola.

## Estados en la consola

| Estado | Mensaje | Color |
|---|---|---|
| Esperar | `Esperando memoria USB...` | gris claro sobre negro |
| Detectar | `USB detectada: Tanque_A` | cian sobre negro |
| Abrir el archivo | `Leyendo archivo...` | blanco sobre azul |
| Mostrar lecturas | `Lectura 1: 24.6 C` | verde claro sobre negro |
| Guardar y finalizar | `Proceso terminado. Puede retirar la USB.` | verde claro sobre negro |
| Error | `Error al abrir lecturas.csv`, `Error en sensor.ini`, `Error en lecturas.csv (linea N)`, `Error al guardar resultados.csv` | rojo claro sobre negro |

Todos los mensajes se escriben en el mismo renglón con `Gotoxy` y se rellenan con espacios hasta 60 columnas, para que un mensaje corto borre lo que quedaba de uno largo.

## Formato de los archivos

**sensor.ini**

```
[sensor]
SITIO=Tanque_A
INTERVALO_MS=2000
```

`SITIO`: de 1 a 20 caracteres (letras, números, `_` y `-`). `INTERVALO_MS`: de 100 a 60000 milisegundos.

**lecturas.csv**: una sola columna con encabezado `temperatura_c` y hasta 500 temperaturas con punto decimal (por ejemplo `24.6`, `-3.25` o `30`).

**resultados.csv** (generado por el programa; reemplaza al anterior en cada sesión exitosa):

```
sitio,numero,temperatura_c
Tanque_A,1,24.6
Tanque_A,2,24.8
```

## Detección de la memoria

`GetLogicalDrives` regresa una máscara de bits con las unidades disponibles (bit 0 = A:, bit 1 = B:, ...). Cada 400 ms el programa compara la máscara actual con la anterior usando `NOT` y `AND`, y así obtiene solo las unidades que acaban de aparecer. En cada una intenta abrir `X:\sensor.ini`; la primera que lo tiene inicia la sesión. Mientras esa unidad siga conectada no vuelve a contar como nueva, por eso cada conexión ejecuta una sola sesión.
