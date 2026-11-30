; Materia: Lenguajes de Interfaz
; Alumno: Luciano Ivan Villa Zuñiga
; Horario: 8:00 am - 9:00 am
; Docente: Dr. José Luis Medina Jiménez
; Práctica: Proyecto estacion monitoreo
; Descripción: Estación de monitoreo simulada con USB. Espera una memoria USB, detecta la letra de la unidad con GetLogicalDrives, lee sensor.ini y lecturas.csv, muestra cada temperatura en un renglón fijo de la consola con colores según el estado y guarda resultados.csv en la misma memoria.

INCLUDE Irvine32.inc

GetLogicalDrives PROTO                  ; WIN32: REGRESA EN EAX LA MASCARA DE UNIDADES (BIT 0 = A:, BIT 1 = B:, ...)

;----------------------------------------------------------
; CONSTANTES DEL PROGRAMA
;----------------------------------------------------------
ESPERA_MS = 400                         ; CADA CUANTO SE REVISAN LAS UNIDADES
PAUSA_ESTADO = 1500                     ; TIEMPO MINIMO PARA VER "USB DETECTADA" Y "LEYENDO ARCHIVO"
PAUSA_ERROR = 3000                      ; TIEMPO MINIMO PARA LEER EL ERROR AL GUARDAR (LA USB YA PUEDE NO ESTAR)
MAX_LECTURAS = 500                      ; MAXIMO DE TEMPERATURAS EN lecturas.csv
TAM_LECTURA = 8                         ; CADA TEMPERATURA: HASTA 7 CARACTERES (EJ. -123.45) + 00h
MAX_SITIO = 20                          ; LONGITUD MAXIMA DEL NOMBRE DEL SITIO
INTERVALO_MIN = 100                     ; INTERVALO MINIMO ENTRE LECTURAS (MS)
INTERVALO_MAX = 60000                   ; INTERVALO MAXIMO ENTRE LECTURAS (MS)
MAX_LINEA = 80                          ; LONGITUD MAXIMA DE UNA LINEA DE LOS ARCHIVOS
TAM_INI = 512                           ; CAPACIDAD DEL BUFFER DE sensor.ini
TAM_CSV = 8192                          ; CAPACIDAD DEL BUFFER DE lecturas.csv
TAM_RESULTADOS = 20480                  ; CAPACIDAD DEL BUFFER DE resultados.csv
NUM_UNIDADES = 26                       ; LETRAS DE LA A A LA Z

; ---- POSICIONES EN LA CONSOLA ----
FILA_INFO = 3                           ; RENGLON CON UNIDAD, SITIO E INTERVALO
FILA_ESTADO = 5                         ; RENGLON FIJO DEL ESTADO Y LAS LECTURAS
FILA_CURSOR = 8                         ; DONDE SE ESTACIONA EL CURSOR
ANCHO_CAMPO = 60                        ; ANCHO QUE SE LIMPIA EN CADA RENGLON

; ---- COLORES (LETRA + FONDO * 16) ----
COLOR_NORMAL = lightGray + (black * 16)
COLOR_ESPERA = lightGray + (black * 16)
COLOR_DETECTADA = cyan + (black * 16)
COLOR_LEYENDO = white + (blue * 16)
COLOR_LECTURA = lightGreen + (black * 16)
COLOR_ERROR = lightRed + (black * 16)

.data
; ---- DETECCION DE UNIDADES ----
mascaraAnterior DWORD 0                 ; UNIDADES QUE HABIA EN LA REVISION ANTERIOR
mascaraSesion DWORD 0                   ; BIT DE LA UNIDAD DE LA SESION ACTUAL
letraSesion BYTE 0                      ; LETRA DE LA UNIDAD DE LA SESION (EJ. 'E')
rutaArchivo BYTE 32 DUP(0)              ; RUTA ARMADA, EJ. "E:\sensor.ini"

; ---- ARCHIVOS ----
nombreIni BYTE "sensor.ini", 0
nombreCSV BYTE "lecturas.csv", 0
nombreResultados BYTE "resultados.csv", 0
handleArchivo DWORD 0                   ; HANDLE DEL ARCHIVO ABIERTO
bytesLeidos DWORD 0                     ; BYTES QUE REGRESO ReadFromFile
bytesEscritos DWORD 0                   ; BYTES QUE REGRESO WriteToFile
longitudResultados DWORD 0              ; BYTES QUE SE DEBEN ESCRIBIR
resultadoCierre DWORD 0                 ; RESULTADO DE CloseFile

; ---- PERFIL (sensor.ini) ----
claveSitio BYTE "SITIO=", 0
claveIntervalo BYTE "INTERVALO_MS=", 0
sitio BYTE (MAX_SITIO + 1) DUP(0)       ; NOMBRE DEL SITIO
intervalo DWORD 0                       ; MILISEGUNDOS ENTRE LECTURAS
tieneSitio BYTE 0                       ; 1 = SE ENCONTRO SITIO=
tieneIntervalo BYTE 0                   ; 1 = SE ENCONTRO INTERVALO_MS=

; ---- LECTURAS (lecturas.csv) ----
encabezadoCSV BYTE "temperatura_c", 0
lecturas BYTE (MAX_LECTURAS * TAM_LECTURA) DUP(0)   ; TEMPERATURAS COMO TEXTO VALIDADO
numLecturas DWORD 0                     ; TEMPERATURAS LEIDAS
lineaError DWORD 0                      ; LINEA CON ERROR (0 = ARCHIVO SIN LECTURAS)

; ---- RESULTADOS (resultados.csv) ----
encabezadoResultados BYTE "sitio,numero,temperatura_c", 0

; ---- BUFFERS ----
bufferIni BYTE (TAM_INI + 1) DUP(0)     ; CONTENIDO DE sensor.ini + 00h
bufferCSV BYTE (TAM_CSV + 1) DUP(0)     ; CONTENIDO DE lecturas.csv + 00h
bufferResultados BYTE TAM_RESULTADOS DUP(0)     ; TEXTO DE resultados.csv
bufferLinea BYTE (MAX_LINEA + 1) DUP(0) ; UNA LINEA DE UN ARCHIVO
bufferEstado BYTE 96 DUP(0)             ; MENSAJE ARMADO PARA EL RENGLON DE ESTADO
bufferInfo BYTE 96 DUP(0)               ; MENSAJE ARMADO PARA EL RENGLON DE INFORMACION

; ---- MENSAJES ----
msjTitulo1 BYTE "=========== ESTACION DE MONITOREO (USB) ===========", 0
msjTitulo2 BYTE "Lenguajes de Interfaz - Unidad 4", 0
msjInfoVacia BYTE "Unidad: --    Sitio: --", 0
msjInfoUnidad BYTE "Unidad: ", 0
msjInfoSitio BYTE "    Sitio: ", 0
msjInfoIntervalo BYTE "    Intervalo: ", 0
msjMs BYTE " ms", 0
msjEsperando BYTE "Esperando memoria USB...", 0
msjDetectada BYTE "USB detectada: ", 0
msjLeyendo BYTE "Leyendo archivo...", 0
msjLectura BYTE "Lectura ", 0
msjSeparador BYTE ": ", 0
msjGrados BYTE " C", 0
msjTerminado BYTE "Proceso terminado. Puede retirar la USB.", 0
msjErrIni BYTE "Error en sensor.ini", 0
msjErrAbrir BYTE "Error al abrir lecturas.csv", 0
msjErrLeer BYTE "Error al leer lecturas.csv", 0
msjErrGrande BYTE "Error: lecturas.csv es demasiado grande", 0
msjErrSinLecturas BYTE "Error: lecturas.csv no tiene lecturas", 0
msjErrLinea1 BYTE "Error en lecturas.csv (linea ", 0
msjErrLinea2 BYTE ")", 0
msjErrGuardar BYTE "Error al guardar resultados.csv", 0

.code
main PROC
    call Clrscr
    call dibujarPantalla                ; TITULO FIJO
    mov mascaraAnterior, 0              ; AL INICIAR TODAS LAS UNIDADES CUENTAN COMO NUEVAS

    estadoEsperar:
        call mostrarEspera              ; "Esperando memoria USB..." EN GRIS

    cicloEspera:
        call GetLogicalDrives           ; EAX = UNIDADES ACTUALES
        mov ebx, mascaraAnterior
        mov mascaraAnterior, eax        ; LA ACTUAL SERA LA ANTERIOR EN LA SIGUIENTE VUELTA
        not ebx                         ; BITS DE LAS UNIDADES QUE NO ESTABAN
        and ebx, eax                    ; EBX = UNIDADES QUE ACABAN DE APARECER
        jz pausaEspera                  ; NO APARECIO NINGUNA

        call buscarPerfil               ; BUSCA sensor.ini EN LAS UNIDADES NUEVAS
        jc pausaEspera                  ; NINGUNA TIENE PERFIL: SE SIGUE ESPERANDO

        call analizarIni                ; LEE SITIO E INTERVALO
        jnc perfilValido
        mov edx, OFFSET msjErrIni       ; PERFIL CON DATOS INVALIDOS
        mov eax, COLOR_ERROR
        call mostrarEstado
        jmp esperarRetiro

    perfilValido:
        call ejecutarSesion             ; DETECTAR, LEER, MOSTRAR Y GUARDAR (UNA SOLA VEZ)

    esperarRetiro:
        call esperarRetiroUSB           ; CONSERVA EL ESTADO FINAL MIENTRAS LA USB SIGA CONECTADA
        jmp estadoEsperar               ; AL RETIRARLA SE VUELVE A ESPERAR

    pausaEspera:
        mov eax, ESPERA_MS
        call Delay                      ; ESPERAR ANTES DE VOLVER A REVISAR
        jmp cicloEspera

    exit                                ; NO SE LLEGA AQUI: EL PROGRAMA QUEDA ABIERTO
main ENDP

;==========================================================
;                 PROCEDIMIENTOS DE PANTALLA
;==========================================================

;----------------------------------------------------------
; dibujarPantalla
; LIMPIA LA CONSOLA E IMPRIME EL TITULO FIJO.
; RECIBE: NADA
; REGRESA: NADA
; CONSERVA: EAX, EDX (USES)
;----------------------------------------------------------
dibujarPantalla PROC USES eax edx
    mov eax, COLOR_NORMAL
    call SetTextColor
    mov dh, 0                           ; FILA 0
    mov dl, 0                           ; COLUMNA 0
    call Gotoxy
    mov edx, OFFSET msjTitulo1
    call WriteString
    call Crlf
    mov edx, OFFSET msjTitulo2
    call WriteString
    ret
dibujarPantalla ENDP

;----------------------------------------------------------
; escribirCampo
; ESCRIBE UN MENSAJE EN UN RENGLON FIJO CON UN COLOR Y RELLENA CON
; ESPACIOS HASTA ANCHO_CAMPO PARA BORRAR LO QUE QUEDABA DE UN MENSAJE
; MAS LARGO. AL TERMINAR ESTACIONA EL CURSOR DEBAJO.
; RECIBE: EDX = DIRECCION DEL MENSAJE, EAX = COLOR, ECX = FILA
; REGRESA: NADA
; CONSERVA: EAX, EBX, ECX, EDX, ESI (USES)
;----------------------------------------------------------
escribirCampo PROC USES eax ebx ecx edx esi
    mov esi, edx                        ; ESI = MENSAJE (GOTOXY USA DH Y DL)
    mov ebx, eax                        ; EBX = COLOR

    mov dh, cl                          ; DH = FILA
    mov dl, 0                           ; DL = COLUMNA 0
    call Gotoxy                         ; EL CURSOR VA AL INICIO DEL CAMPO
    mov eax, ebx
    call SetTextColor                   ; COLOR ANTES DE ESCRIBIR

    mov edx, esi
    call WriteString                    ; MENSAJE
    call longitudCadena                 ; EAX = CARACTERES ESCRITOS
    mov ebx, eax

    rellenar:
        cmp ebx, ANCHO_CAMPO
        jae finCampo                    ; YA SE CUBRIO TODO EL CAMPO
        mov al, ' '
        call WriteChar                  ; ESPACIO CON EL MISMO COLOR
        inc ebx
        jmp rellenar

    finCampo:
        mov eax, COLOR_NORMAL
        call SetTextColor               ; REGRESAR AL COLOR NORMAL
        mov dh, FILA_CURSOR
        mov dl, 0
        call Gotoxy                     ; EL CURSOR NO SE QUEDA SOBRE EL CAMPO
        ret
escribirCampo ENDP

;----------------------------------------------------------
; mostrarEstado
; ESCRIBE UN MENSAJE EN EL RENGLON DE ESTADO.
; RECIBE: EDX = DIRECCION DEL MENSAJE, EAX = COLOR
; REGRESA: NADA
; CONSERVA: ECX (USES)
;----------------------------------------------------------
mostrarEstado PROC USES ecx
    mov ecx, FILA_ESTADO
    call escribirCampo
    ret
mostrarEstado ENDP

;----------------------------------------------------------
; mostrarEspera
; MUESTRA EL ESTADO DE ESPERA Y BORRA LOS DATOS DE LA SESION ANTERIOR.
; RECIBE: NADA
; REGRESA: NADA
; CONSERVA: EAX, ECX, EDX (USES)
;----------------------------------------------------------
mostrarEspera PROC USES eax ecx edx
    mov edx, OFFSET msjInfoVacia
    mov eax, COLOR_NORMAL
    mov ecx, FILA_INFO
    call escribirCampo                  ; "Unidad: --    Sitio: --"
    mov edx, OFFSET msjEsperando
    mov eax, COLOR_ESPERA
    call mostrarEstado                  ; GRIS CLARO SOBRE NEGRO
    ret
mostrarEspera ENDP

;----------------------------------------------------------
; mostrarInfo
; MUESTRA "Unidad: E:    Sitio: Tanque_A    Intervalo: 2000 ms".
; RECIBE: letraSesion, sitio E intervalo YA CARGADOS
; REGRESA: NADA
; CONSERVA: EAX, ECX, EDX, EDI (USES)
;----------------------------------------------------------
mostrarInfo PROC USES eax ecx edx edi
    mov edi, OFFSET bufferInfo
    mov edx, OFFSET msjInfoUnidad
    call copiarCadena                   ; "Unidad: "
    mov al, letraSesion
    mov [edi], al                       ; LETRA
    inc edi
    mov BYTE PTR [edi], ':'
    inc edi
    mov edx, OFFSET msjInfoSitio
    call copiarCadena                   ; "    Sitio: "
    mov edx, OFFSET sitio
    call copiarCadena                   ; NOMBRE DEL SITIO
    mov edx, OFFSET msjInfoIntervalo
    call copiarCadena                   ; "    Intervalo: "
    mov eax, intervalo
    call convertirDecimal               ; MILISEGUNDOS
    mov edx, OFFSET msjMs
    call copiarCadena                   ; " ms"

    mov edx, OFFSET bufferInfo
    mov eax, COLOR_NORMAL
    mov ecx, FILA_INFO
    call escribirCampo
    ret
mostrarInfo ENDP

;----------------------------------------------------------
; mostrarErrorLinea
; MUESTRA "Error en lecturas.csv (linea N)" EN ROJO.
; RECIBE: EAX = NUMERO DE LINEA
; REGRESA: NADA
; CONSERVA: EAX, EDX, EDI (USES)
;----------------------------------------------------------
mostrarErrorLinea PROC USES eax edx edi
    mov edi, OFFSET bufferEstado
    mov edx, OFFSET msjErrLinea1
    call copiarCadena                   ; "Error en lecturas.csv (linea "
    call convertirDecimal               ; NUMERO DE LINEA
    mov edx, OFFSET msjErrLinea2
    call copiarCadena                   ; ")"
    mov edx, OFFSET bufferEstado
    mov eax, COLOR_ERROR
    call mostrarEstado
    ret
mostrarErrorLinea ENDP

;==========================================================
;            PROCEDIMIENTOS DE CADENAS Y NUMEROS
;==========================================================

;----------------------------------------------------------
; longitudCadena
; CUENTA LOS CARACTERES DE UNA CADENA TERMINADA EN 00h.
; RECIBE: EDX = DIRECCION DE LA CADENA
; REGRESA: EAX = LONGITUD
; CONSERVA: ESI (USES)
;----------------------------------------------------------
longitudCadena PROC USES esi
    mov esi, edx
    mov eax, 0
    contar:
        cmp BYTE PTR [esi], 0
        je finContar
        inc eax
        inc esi
        jmp contar
    finContar:
        ret
longitudCadena ENDP

;----------------------------------------------------------
; copiarCadena
; COPIA UNA CADENA TERMINADA EN 00h (INCLUYE EL 00h).
; RECIBE: EDX = ORIGEN, EDI = DESTINO
; REGRESA: EDI = DIRECCION DEL 00h COPIADO (PARA SEGUIR CONCATENANDO)
; CONSERVA: EAX, ESI (USES)
;----------------------------------------------------------
copiarCadena PROC USES eax esi
    mov esi, edx
    copiar:
        mov al, [esi]
        mov [edi], al
        cmp al, 0
        je finCopiar                    ; SE COPIO EL 00h
        inc esi
        inc edi
        jmp copiar
    finCopiar:
        ret
copiarCadena ENDP

;----------------------------------------------------------
; compararCadenas
; COMPARA DOS CADENAS TERMINADAS EN 00h.
; RECIBE: EDX = CADENA 1, EDI = CADENA 2
; REGRESA: ZF = 1 SI SON IGUALES, ZF = 0 SI SON DIFERENTES
; CONSERVA: EAX, ESI (USES)
;----------------------------------------------------------
compararCadenas PROC USES eax esi
    mov esi, 0
    comparar:
        mov al, [edx + esi]
        cmp al, [edi + esi]
        jne finComparar                 ; DIFERENTES: ZF = 0
        cmp al, 0
        je finComparar                  ; AMBAS TERMINARON: ZF = 1
        inc esi
        jmp comparar
    finComparar:
        ret                             ; LOS POP DE USES NO CAMBIAN ZF
compararCadenas ENDP

;----------------------------------------------------------
; empiezaCon
; REVISA SI UNA CADENA EMPIEZA CON UN PREFIJO (EJ. "SITIO=").
; RECIBE: EDX = CADENA, EDI = PREFIJO
; REGRESA: CF = 0 Y ESI = PRIMER CARACTER DESPUES DEL PREFIJO;
;          CF = 1 SI NO EMPIEZA CON EL PREFIJO
; MODIFICA: ESI (RESULTADO, FUERA DE USES)
; CONSERVA: EAX, EBX (USES)
;----------------------------------------------------------
empiezaCon PROC USES eax ebx
    mov esi, edx                        ; ESI RECORRE LA CADENA
    mov ebx, edi                        ; EBX RECORRE EL PREFIJO
    compararPrefijo:
        mov al, [ebx]
        cmp al, 0
        je siEmpieza                    ; SE TERMINO EL PREFIJO: TODO COINCIDIO
        cmp al, [esi]
        jne noEmpieza
        inc esi
        inc ebx
        jmp compararPrefijo
    siEmpieza:
        clc
        ret
    noEmpieza:
        stc
        ret
empiezaCon ENDP

;----------------------------------------------------------
; convertirDecimal
; CONVIERTE UN NUMERO SIN SIGNO A CADENA DECIMAL.
; RECIBE: EAX = NUMERO, EDI = DIRECCION DEL BUFFER DESTINO
; REGRESA: EDI = DIRECCION DEL 00h ESCRITO
; CONSERVA: EAX, EBX, ECX, EDX (USES)
;----------------------------------------------------------
convertirDecimal PROC USES eax ebx ecx edx
    mov ebx, 10
    mov ecx, 0                          ; CONTADOR DE DIGITOS
    extraerDigitos:
        mov edx, 0
        div ebx                         ; EAX = COCIENTE, EDX = RESIDUO
        push edx                        ; EL DIGITO SE GUARDA EN LA PILA
        inc ecx
        cmp eax, 0
        jne extraerDigitos
    construirCadena:
        pop edx                         ; SALE PRIMERO EL DIGITO DE MAYOR VALOR
        add dl, '0'
        mov [edi], dl
        inc edi
        loop construirCadena
    mov BYTE PTR [edi], 0
    ret
convertirDecimal ENDP

;----------------------------------------------------------
; convertirEntero
; CONVIERTE UNA CADENA DE DIGITOS A NUMERO (ACUMULADO * 10 + DIGITO).
; RECIBE: EDX = DIRECCION DE LA CADENA
; REGRESA: EAX = NUMERO; CF = 1 SI ESTA VACIA, TIENE OTROS CARACTERES
;          O NO CABE EN 32 BITS
; MODIFICA: EAX (RESULTADO, FUERA DE USES)
; CONSERVA: EBX, ECX, EDX, ESI (USES)
;----------------------------------------------------------
convertirEntero PROC USES ebx ecx edx esi
    mov esi, edx
    cmp BYTE PTR [esi], 0
    je enteroInvalido                   ; CADENA VACIA
    mov eax, 0
    mov ecx, 10
    siguienteDigito:
        movzx ebx, BYTE PTR [esi]
        cmp ebx, 0
        je enteroValido                 ; FIN DE LA CADENA
        cmp bl, '0'
        jb enteroInvalido
        cmp bl, '9'
        ja enteroInvalido
        sub ebx, '0'
        mul ecx                         ; EDX:EAX = ACUMULADO * 10
        jc enteroInvalido               ; DESBORDAMIENTO
        add eax, ebx
        jc enteroInvalido
        inc esi
        jmp siguienteDigito
    enteroValido:
        clc
        ret
    enteroInvalido:
        stc
        ret
convertirEntero ENDP

;----------------------------------------------------------
; extraerLinea
; COPIA UNA LINEA DEL ARCHIVO (HASTA CR, LF O 00h) Y AVANZA ESI.
; RECIBE: ESI = POSICION EN EL ARCHIVO, EDI = DESTINO
; REGRESA: ESI = INICIO DE LA SIGUIENTE LINEA, EAX = LONGITUD;
;          CF = 1 SI LA LINEA PASA DE MAX_LINEA CARACTERES
; MODIFICA: EAX, ESI (RESULTADOS, FUERA DE USES)
; CONSERVA: EDX, EDI (USES)
;----------------------------------------------------------
extraerLinea PROC USES edx edi
    mov eax, 0
    copiarCaracter:
        mov dl, [esi]
        cmp dl, 0
        je finLinea                     ; FIN DEL ARCHIVO
        cmp dl, 0Ah
        je saltoLinea                   ; LF
        cmp dl, 0Dh
        je retornoCarro                 ; CR
        cmp eax, MAX_LINEA
        jae lineaMuyLarga
        mov [edi], dl
        inc edi
        inc eax
        inc esi
        jmp copiarCaracter
    retornoCarro:
        inc esi                         ; SALTAR CR
        cmp BYTE PTR [esi], 0Ah
        jne finLinea
    saltoLinea:
        inc esi                         ; SALTAR LF
    finLinea:
        mov BYTE PTR [edi], 0
        clc
        ret
    lineaMuyLarga:
        stc
        ret
extraerLinea ENDP

;----------------------------------------------------------
; saltarBOM
; SI EL TEXTO EMPIEZA CON LA MARCA UTF-8 (EF BB BF) LA SALTA.
; (EL BLOC DE NOTAS O EXCEL PUEDEN AGREGARLA AL GUARDAR)
; RECIBE: ESI = INICIO DEL TEXTO
; REGRESA: ESI = PRIMER CARACTER UTIL
; MODIFICA: ESI (RESULTADO)
;----------------------------------------------------------
saltarBOM PROC
    cmp BYTE PTR [esi], 0EFh
    jne sinBOM
    cmp BYTE PTR [esi + 1], 0BBh
    jne sinBOM
    cmp BYTE PTR [esi + 2], 0BFh
    jne sinBOM
    add esi, 3                          ; SALTAR LOS 3 BYTES DE LA MARCA
    sinBOM:
        ret
saltarBOM ENDP

;==========================================================
;              PROCEDIMIENTOS DE LA MEMORIA USB
;==========================================================

;----------------------------------------------------------
; armarRuta
; ARMA LA RUTA "X:\archivo" CON LA LETRA DE LA SESION.
; RECIBE: EDX = NOMBRE DEL ARCHIVO, letraSesion
; REGRESA: rutaArchivo CON LA RUTA, EDX = OFFSET rutaArchivo
; MODIFICA: EDX (RESULTADO, FUERA DE USES)
; CONSERVA: EAX, EDI (USES)
;----------------------------------------------------------
armarRuta PROC USES eax edi
    mov edi, OFFSET rutaArchivo
    mov al, letraSesion
    mov [edi], al                       ; LETRA DE LA UNIDAD
    mov BYTE PTR [edi + 1], ':'
    mov BYTE PTR [edi + 2], '\'         ; RAIZ DE LA UNIDAD
    add edi, 3
    call copiarCadena                   ; NOMBRE DEL ARCHIVO
    mov edx, OFFSET rutaArchivo
    ret
armarRuta ENDP

;----------------------------------------------------------
; buscarPerfil
; RECORRE LOS BITS DE LAS UNIDADES NUEVAS. EN CADA UNA INTENTA ABRIR
; X:\sensor.ini; EN LA PRIMERA QUE LO TENGA LO LEE COMPLETO.
; RECIBE: EBX = MASCARA DE UNIDADES NUEVAS
; REGRESA: CF = 0 SI ENCONTRO PERFIL (letraSesion, mascaraSesion,
;          bufferIni TERMINADO EN 00h); CF = 1 SI NINGUNA LO TIENE
; CONSERVA: EAX, EBX, ECX, EDX, ESI, EDI (USES)
;----------------------------------------------------------
buscarPerfil PROC USES eax ebx ecx edx esi edi
    mov esi, 0                          ; ESI = NUMERO DE BIT (0 = A:)
                                        ; SE USA ESI PORQUE LAS FUNCIONES DE WINDOWS PUEDEN CAMBIAR ECX Y EDX
    revisarBit:
        cmp esi, NUM_UNIDADES
        jae sinPerfil                   ; SE REVISARON LAS 26 LETRAS
        mov edi, 1
        mov ecx, esi
        shl edi, cl                     ; EDI = MASCARA CON SOLO EL BIT DE ESTA LETRA
        test ebx, edi
        jz siguienteBit                 ; ESTA UNIDAD NO ES NUEVA

        mov eax, esi
        add al, 'A'                     ; NUMERO DE BIT -> LETRA
        mov letraSesion, al
        mov edx, OFFSET nombreIni
        call armarRuta                  ; EDX = "X:\sensor.ini"
        call OpenInputFile              ; EAX = HANDLE
        cmp eax, INVALID_HANDLE_VALUE
        je siguienteBit                 ; ESTA UNIDAD NO TIENE PERFIL

        mov handleArchivo, eax
        mov mascaraSesion, edi          ; ESTA SERA LA UNIDAD DE LA SESION
        mov edx, OFFSET bufferIni
        mov ecx, TAM_INI
        call ReadFromFile               ; CF = 0: EAX = BYTES LEIDOS
        jnc guardarBytesIni
        mov eax, 0                      ; SI FALLA LA LECTURA SE TOMA COMO PERFIL VACIO
    guardarBytesIni:
        mov bytesLeidos, eax
        mov eax, handleArchivo
        call CloseFile

        mov eax, bytesLeidos
        cmp eax, TAM_INI
        jb terminarIni
        mov eax, 0                      ; SI LLENO EL BUFFER SE TOMA COMO PERFIL INVALIDO
    terminarIni:
        mov bufferIni[eax], 0           ; 00h DESPUES DEL ULTIMO BYTE LEIDO
        clc
        ret

    siguienteBit:
        inc esi
        jmp revisarBit

    sinPerfil:
        stc
        ret
buscarPerfil ENDP

;----------------------------------------------------------
; analizarIni
; LEE SITIO= E INTERVALO_MS= DE bufferIni. IGNORA LINEAS VACIAS,
; SECCIONES ([sensor]) Y COMENTARIOS (;).
; RECIBE: bufferIni TERMINADO EN 00h
; REGRESA: CF = 0 SI EL PERFIL ES VALIDO (sitio E intervalo LLENOS);
;          CF = 1 SI FALTA UN DATO O ES INVALIDO
; CONSERVA: EAX, EDX, ESI, EDI (USES)
;----------------------------------------------------------
analizarIni PROC USES eax edx esi edi
    mov tieneSitio, 0
    mov tieneIntervalo, 0
    mov esi, OFFSET bufferIni
    call saltarBOM

    siguienteLinea:
        cmp BYTE PTR [esi], 0
        je revisarDatos                 ; FIN DEL ARCHIVO
        mov edi, OFFSET bufferLinea
        call extraerLinea               ; EAX = LONGITUD
        jc iniInvalido                  ; LINEA DEMASIADO LARGA
        cmp eax, 0
        je siguienteLinea               ; LINEA VACIA
        cmp bufferLinea, '['
        je siguienteLinea               ; SECCION [sensor]
        cmp bufferLinea, ';'
        je siguienteLinea               ; COMENTARIO

        push esi                        ; GUARDAMOS LA POSICION EN EL ARCHIVO
        mov edx, OFFSET bufferLinea
        mov edi, OFFSET claveSitio
        call empiezaCon                 ; ESI = VALOR DESPUES DE "SITIO="
        jc probarIntervalo
        mov edx, esi
        call validarSitio
        jc lineaInvalida
        mov edi, OFFSET sitio
        call copiarCadena               ; GUARDAR EL SITIO
        mov tieneSitio, 1
        pop esi
        jmp siguienteLinea

    probarIntervalo:
        mov edi, OFFSET claveIntervalo
        call empiezaCon                 ; ESI = VALOR DESPUES DE "INTERVALO_MS="
        jc otraClave
        mov edx, esi
        call convertirEntero            ; EAX = MILISEGUNDOS
        jc lineaInvalida
        cmp eax, INTERVALO_MIN
        jb lineaInvalida
        cmp eax, INTERVALO_MAX
        ja lineaInvalida
        mov intervalo, eax
        mov tieneIntervalo, 1
    otraClave:
        pop esi                         ; OTRAS CLAVES SE IGNORAN
        jmp siguienteLinea

    lineaInvalida:
        pop esi
        jmp iniInvalido

    revisarDatos:
        cmp tieneSitio, 1
        jne iniInvalido                 ; FALTA SITIO=
        cmp tieneIntervalo, 1
        jne iniInvalido                 ; FALTA INTERVALO_MS=
        clc
        ret

    iniInvalido:
        stc
        ret
analizarIni ENDP

;----------------------------------------------------------
; validarSitio
; REVISA QUE EL SITIO TENGA DE 1 A 20 CARACTERES: LETRAS, DIGITOS, _ O -.
; RECIBE: EDX = DIRECCION DE LA CADENA
; REGRESA: CF = 0 SI ES VALIDO, CF = 1 SI ES INVALIDO
; CONSERVA: EAX, ESI (USES)
;----------------------------------------------------------
validarSitio PROC USES eax esi
    call longitudCadena                 ; EAX = LONGITUD
    cmp eax, 0
    je sitioInvalido                    ; VACIO
    cmp eax, MAX_SITIO
    ja sitioInvalido                    ; MAS DE 20 CARACTERES

    mov esi, edx
    revisarCaracter:
        mov al, [esi]
        cmp al, 0
        je sitioValido                  ; SE REVISARON TODOS
        cmp al, '_'
        je siguienteCaracter
        cmp al, '-'
        je siguienteCaracter
        cmp al, '0'
        jb sitioInvalido
        cmp al, '9'
        jbe siguienteCaracter           ; DIGITO
        cmp al, 'A'
        jb sitioInvalido
        cmp al, 'Z'
        jbe siguienteCaracter           ; MAYUSCULA
        cmp al, 'a'
        jb sitioInvalido
        cmp al, 'z'
        ja sitioInvalido                ; NO ES MINUSCULA
    siguienteCaracter:
        inc esi
        jmp revisarCaracter

    sitioValido:
        clc
        ret
    sitioInvalido:
        stc
        ret
validarSitio ENDP

;----------------------------------------------------------
; validarTemperatura
; REVISA EL FORMATO DE UNA TEMPERATURA: SIGNO - OPCIONAL, 1 A 3 DIGITOS
; Y OPCIONALMENTE UN PUNTO CON 1 O 2 DECIMALES (EJ. 24.6, -3.25, 30).
; RECIBE: EDX = DIRECCION DE LA CADENA
; REGRESA: CF = 0 SI ES VALIDA, CF = 1 SI ES INVALIDA
; CONSERVA: EAX, ECX, ESI (USES)
;----------------------------------------------------------
validarTemperatura PROC USES eax ecx esi
    mov esi, edx
    cmp BYTE PTR [esi], '-'
    jne parteEntera
    inc esi                             ; SALTAR EL SIGNO

    parteEntera:
        mov ecx, 0                      ; DIGITOS ENTEROS
    contarEnteros:
        mov al, [esi]
        cmp al, '0'
        jb finEnteros
        cmp al, '9'
        ja finEnteros
        inc ecx
        inc esi
        jmp contarEnteros
    finEnteros:
        cmp ecx, 1
        jb temperaturaInvalida          ; DEBE HABER AL MENOS UN DIGITO
        cmp ecx, 3
        ja temperaturaInvalida          ; MAXIMO 3 DIGITOS ENTEROS
        cmp al, 0
        je temperaturaValida            ; SIN DECIMALES
        cmp al, '.'
        jne temperaturaInvalida         ; CUALQUIER OTRO CARACTER (COMA, ESPACIO, LETRA)
        inc esi

        mov ecx, 0                      ; DIGITOS DECIMALES
    contarDecimales:
        mov al, [esi]
        cmp al, '0'
        jb finDecimales
        cmp al, '9'
        ja finDecimales
        inc ecx
        inc esi
        jmp contarDecimales
    finDecimales:
        cmp ecx, 1
        jb temperaturaInvalida          ; PUNTO SIN DECIMALES
        cmp ecx, 2
        ja temperaturaInvalida          ; MAS DE 2 DECIMALES
        cmp al, 0
        jne temperaturaInvalida         ; SOBRAN CARACTERES

    temperaturaValida:
        clc
        ret
    temperaturaInvalida:
        stc
        ret
validarTemperatura ENDP

;----------------------------------------------------------
; analizarCSV
; VALIDA bufferCSV Y GUARDA LAS TEMPERATURAS EN EL ARREGLO lecturas
; EN EL MISMO ORDEN DEL ARCHIVO. EL ENCABEZADO DEBE SER temperatura_c;
; LAS LINEAS VACIAS SE IGNORAN.
; RECIBE: bufferCSV TERMINADO EN 00h
; REGRESA: CF = 0 SI ES VALIDO (numLecturas > 0);
;          CF = 1 SI ES INVALIDO (lineaError = LINEA, 0 SI NO HAY LECTURAS)
; CONSERVA: EAX, EBX, EDX, ESI, EDI (USES)
;----------------------------------------------------------
analizarCSV PROC USES eax ebx edx esi edi
    mov numLecturas, 0
    mov lineaError, 1
    mov esi, OFFSET bufferCSV
    call saltarBOM

    ; ---- ENCABEZADO ----
    mov edi, OFFSET bufferLinea
    call extraerLinea
    jc csvInvalido
    mov edx, OFFSET bufferLinea
    mov edi, OFFSET encabezadoCSV
    call compararCadenas
    jne csvInvalido                     ; ENCABEZADO INCORRECTO

    siguienteFila:
        cmp BYTE PTR [esi], 0
        je finArchivo
        inc lineaError                  ; NUMERO DE LA LINEA ACTUAL
        mov edi, OFFSET bufferLinea
        call extraerLinea               ; EAX = LONGITUD
        jc csvInvalido
        cmp eax, 0
        je siguienteFila                ; LINEA VACIA
        cmp numLecturas, MAX_LECTURAS
        jae csvInvalido                 ; MAS DE 500 LECTURAS

        mov edx, OFFSET bufferLinea
        call validarTemperatura
        jc csvInvalido

        mov eax, numLecturas
        mov ebx, TAM_LECTURA
        mul ebx                         ; EAX = INDICE * 8
        add eax, OFFSET lecturas
        mov edi, eax                    ; EDI = POSICION EN EL ARREGLO
        mov edx, OFFSET bufferLinea
        call copiarCadena               ; SE GUARDA EL TEXTO TAL CUAL
        inc numLecturas
        jmp siguienteFila

    finArchivo:
        cmp numLecturas, 0
        jne csvValido
        mov lineaError, 0               ; SOLO TRAE EL ENCABEZADO
        jmp csvInvalido

    csvValido:
        clc
        ret
    csvInvalido:
        stc
        ret
analizarCSV ENDP

;----------------------------------------------------------
; leerLecturas
; ABRE X:\lecturas.csv, LO LEE COMPLETO Y LO VALIDA. SI HAY ERROR
; LO MUESTRA EN ROJO.
; RECIBE: letraSesion
; REGRESA: CF = 0 SI LAS LECTURAS QUEDARON EN EL ARREGLO; CF = 1 SI HUBO ERROR
; CONSERVA: EAX, ECX, EDX (USES)
;----------------------------------------------------------
leerLecturas PROC USES eax ecx edx
    mov edx, OFFSET nombreCSV
    call armarRuta                      ; EDX = "X:\lecturas.csv"
    call OpenInputFile                  ; EAX = HANDLE
    cmp eax, INVALID_HANDLE_VALUE
    jne archivoAbierto
    mov edx, OFFSET msjErrAbrir         ; FALTA O NO SE PUEDE ABRIR
    jmp mostrarFalla

    archivoAbierto:
        mov handleArchivo, eax
        mov edx, OFFSET bufferCSV
        mov ecx, TAM_CSV
        call ReadFromFile               ; CF = 0: EAX = BYTES LEIDOS
        jc falloLectura
        mov bytesLeidos, eax
        mov eax, handleArchivo
        call CloseFile

        mov eax, bytesLeidos
        cmp eax, TAM_CSV
        jb tamanoCorrecto
        mov edx, OFFSET msjErrGrande    ; LLENO EL BUFFER: PUEDE HABER MAS DATOS
        jmp mostrarFalla

    tamanoCorrecto:
        mov bufferCSV[eax], 0           ; SOLO SE PROCESAN LOS BYTES ENTREGADOS
        call analizarCSV
        jnc lecturasListas
        mov eax, lineaError
        cmp eax, 0
        je sinLecturas
        call mostrarErrorLinea          ; "Error en lecturas.csv (linea N)"
        stc
        ret
    sinLecturas:
        mov edx, OFFSET msjErrSinLecturas
        jmp mostrarFalla

    falloLectura:
        mov eax, handleArchivo
        call CloseFile
        mov edx, OFFSET msjErrLeer

    mostrarFalla:
        mov eax, COLOR_ERROR
        call mostrarEstado
        stc
        ret

    lecturasListas:
        clc
        ret
leerLecturas ENDP

;----------------------------------------------------------
; mostrarLecturas
; MUESTRA UNA LECTURA POR INTERVALO EN EL RENGLON DE ESTADO
; ("Lectura N: T C") Y AGREGA LA MISMA FILA A bufferResultados.
; RECIBE: lecturas, numLecturas, sitio, intervalo
; REGRESA: longitudResultados = BYTES DE resultados.csv
; CONSERVA: EAX, EBX, ECX, EDX, ESI, EDI (USES)
;----------------------------------------------------------
mostrarLecturas PROC USES eax ebx ecx edx esi edi
    ; ---- ENCABEZADO DE resultados.csv ----
    mov edi, OFFSET bufferResultados
    mov edx, OFFSET encabezadoResultados
    call copiarCadena
    mov BYTE PTR [edi], 0Dh             ; FIN DE LINEA CR LF
    mov BYTE PTR [edi + 1], 0Ah
    add edi, 2
    mov ebx, edi                        ; EBX = POSICION DE ESCRITURA EN RESULTADOS

    mov esi, OFFSET lecturas            ; ESI = PRIMERA TEMPERATURA
    mov ecx, 1                          ; ECX = NUMERO DE LECTURA

    siguienteLectura:
        cmp ecx, numLecturas
        ja finLecturas

        ; ---- CONSOLA: "Lectura N: T C" ----
        mov edi, OFFSET bufferEstado
        mov edx, OFFSET msjLectura
        call copiarCadena               ; "Lectura "
        mov eax, ecx
        call convertirDecimal           ; N
        mov edx, OFFSET msjSeparador
        call copiarCadena               ; ": "
        mov edx, esi
        call copiarCadena               ; TEMPERATURA
        mov edx, OFFSET msjGrados
        call copiarCadena               ; " C"
        mov edx, OFFSET bufferEstado
        mov eax, COLOR_LECTURA
        call mostrarEstado              ; VERDE CLARO, MISMO RENGLON

        ; ---- RESULTADOS: "sitio,N,T" ----
        mov edi, ebx
        mov edx, OFFSET sitio
        call copiarCadena               ; SITIO
        mov BYTE PTR [edi], ','
        inc edi
        mov eax, ecx
        call convertirDecimal           ; NUMERO
        mov BYTE PTR [edi], ','
        inc edi
        mov edx, esi
        call copiarCadena               ; TEMPERATURA
        mov BYTE PTR [edi], 0Dh         ; FIN DE LINEA
        mov BYTE PTR [edi + 1], 0Ah
        add edi, 2
        mov ebx, edi

        mov eax, intervalo
        call Delay                      ; LA LECTURA SE VE DURANTE UN INTERVALO
        add esi, TAM_LECTURA            ; SIGUIENTE TEMPERATURA
        inc ecx
        jmp siguienteLectura

    finLecturas:
        mov eax, ebx
        sub eax, OFFSET bufferResultados    ; BYTES = FIN - INICIO
        mov longitudResultados, eax
        ret
mostrarLecturas ENDP

;----------------------------------------------------------
; guardarResultados
; CREA (O REEMPLAZA) X:\resultados.csv Y ESCRIBE bufferResultados.
; COMPRUEBA QUE SE ESCRIBIERAN TODOS LOS BYTES Y QUE EL ARCHIVO SE CERRARA.
; RECIBE: bufferResultados, longitudResultados, letraSesion
; REGRESA: CF = 0 SI SE GUARDO, CF = 1 SI HUBO ERROR
; CONSERVA: EAX, ECX, EDX (USES)
;----------------------------------------------------------
guardarResultados PROC USES eax ecx edx
    mov edx, OFFSET nombreResultados
    call armarRuta                      ; EDX = "X:\resultados.csv"
    call CreateOutputFile               ; EAX = HANDLE (REEMPLAZA EL ANTERIOR)
    cmp eax, INVALID_HANDLE_VALUE
    je errorGuardar                     ; NO SE PUDO CREAR (EJ. SE RETIRO LA USB)
    mov handleArchivo, eax

    mov edx, OFFSET bufferResultados
    mov ecx, longitudResultados
    call WriteToFile                    ; CF = 0: EAX = BYTES ESCRITOS
    jnc guardarBytes
    mov eax, 0                          ; SI HUBO ERROR SE CUENTAN 0 BYTES
    guardarBytes:
        mov bytesEscritos, eax
        mov eax, handleArchivo
        call CloseFile                  ; EAX = 0 SI FALLO EL CIERRE
        mov resultadoCierre, eax

        mov eax, bytesEscritos
        cmp eax, longitudResultados
        jne errorGuardar                ; NO SE ESCRIBIERON TODOS LOS BYTES
        cmp resultadoCierre, 0
        je errorGuardar
        clc
        ret

    errorGuardar:
        mov edx, OFFSET msjErrGuardar
        mov eax, COLOR_ERROR
        call mostrarEstado
        mov eax, PAUSA_ERROR
        call Delay                      ; SI SE RETIRO LA USB, EL ERROR SE VE ANTES DE VOLVER A ESPERAR
        stc
        ret
guardarResultados ENDP

;----------------------------------------------------------
; ejecutarSesion
; SESION COMPLETA CON UNA USB QUE TIENE PERFIL VALIDO:
; DETECTADA -> LEYENDO -> LECTURAS -> GUARDAR -> TERMINADO.
; RECIBE: letraSesion, sitio E intervalo CARGADOS
; REGRESA: NADA (EL ULTIMO MENSAJE QUEDA EN PANTALLA)
; CONSERVA: EAX, EDX, EDI (USES)
;----------------------------------------------------------
ejecutarSesion PROC USES eax edx edi
    ; ---- 2. DETECTAR ----
    call mostrarInfo                    ; UNIDAD, SITIO E INTERVALO
    mov edi, OFFSET bufferEstado
    mov edx, OFFSET msjDetectada
    call copiarCadena                   ; "USB detectada: "
    mov edx, OFFSET sitio
    call copiarCadena                   ; NOMBRE DEL SITIO
    mov edx, OFFSET bufferEstado
    mov eax, COLOR_DETECTADA
    call mostrarEstado                  ; CIAN SOBRE NEGRO
    mov eax, PAUSA_ESTADO
    call Delay

    ; ---- 3. ABRIR EL ARCHIVO ----
    mov edx, OFFSET msjLeyendo
    mov eax, COLOR_LEYENDO
    call mostrarEstado                  ; BLANCO SOBRE AZUL
    mov eax, PAUSA_ESTADO
    call Delay                          ; QUE EL ESTADO SE VEA EN LA DEMOSTRACION (LEER ES INSTANTANEO)
    call leerLecturas
    jc terminar                         ; EL ERROR YA SE MOSTRO EN ROJO

    ; ---- 4. MOSTRAR LAS LECTURAS ----
    call mostrarLecturas

    ; ---- 5. GUARDAR Y FINALIZAR ----
    call guardarResultados
    jc terminar                         ; EL ERROR YA SE MOSTRO EN ROJO
    mov edx, OFFSET msjTerminado
    mov eax, COLOR_LECTURA
    call mostrarEstado                  ; VERDE CLARO SOBRE NEGRO

    terminar:
        ret
ejecutarSesion ENDP

;----------------------------------------------------------
; esperarRetiroUSB
; REVISA CADA ESPERA_MS SI LA UNIDAD DE LA SESION SIGUE CONECTADA.
; MIENTRAS SIGA, EL MENSAJE FINAL SE QUEDA EN PANTALLA.
; RECIBE: mascaraSesion
; REGRESA: mascaraAnterior = UNIDADES QUE QUEDAN AL RETIRAR LA USB
; CONSERVA: EAX, ECX, EDX (USES)
;----------------------------------------------------------
esperarRetiroUSB PROC USES eax ecx edx
    revisarUnidad:
        call GetLogicalDrives           ; EAX = UNIDADES ACTUALES
        test eax, mascaraSesion
        jz usbRetirada                  ; EL BIT DE LA SESION SE APAGO
        mov eax, ESPERA_MS
        call Delay
        jmp revisarUnidad

    usbRetirada:
        mov mascaraAnterior, eax        ; LA PROXIMA CONEXION SE DETECTA COMO NUEVA
        mov mascaraSesion, 0
        ret
esperarRetiroUSB ENDP

END main
