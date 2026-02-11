# Burguerking Job (ESX Legacy)

Script completo de trabajo tipo hamburgueseria para FiveM, compatible con:

- `es_extended` (ESX Legacy)
- `ox_inventory`
- `oxmysql`
- `ox_lib`
- `ox_target`

Incluye pedidos de clientes, tablet en tiempo real para empleados (F5), gestion de caja para jefe, compra de insumos y cocina paso a paso con barra de progreso.

---

## Caracteristicas

- Punto de **pedido cliente** (NUI HTML/CSS/JS).
- Punto de **retiro de pedido** para el cliente.
- **Tablet de empleados (F5)** con ordenes en tiempo real:
  - ver pedidos
  - tomar pedido
  - cancelar pedido
- Punto de **despensa** para retirar ingredientes usando stock interno.
- Punto de **cocina** para preparar pedidos paso por paso:
  - valida ingredientes requeridos
  - muestra barra de progreso por cada ingrediente
  - consume items de `ox_inventory`
  - deja el pedido en estado "listo para retiro"
- Punto de **jefe**:
  - ver saldo de caja
  - depositar dinero
  - retirar dinero
  - comprar insumos para reponer stock
- Persistencia en MySQL:
  - caja de sociedad
  - stock de insumos
  - historial de pedidos

---

## Estructura

```txt
burguerking/
├── client/
│   └── main.lua
├── server/
│   └── main.lua
├── web/
│   ├── index.html
│   ├── style.css
│   └── app.js
├── sql/
│   ├── burguerking.sql
│   └── job_burgerking.sql
├── docs/
│   └── ox_inventory_items.lua
├── config.lua
└── fxmanifest.lua
```

---

## Instalacion

1. Copia la carpeta `burguerking` en tu carpeta `resources`.

2. Importa SQL:
   - `sql/burguerking.sql`
   - `sql/job_burgerking.sql` (si aun no existe ese trabajo en tu DB)

3. Agrega los items en `ox_inventory`:
   - Usa como base el archivo `docs/ox_inventory_items.lua`
   - Copia cada item dentro de `ox_inventory/data/items.lua`

4. Verifica dependencias en `server.cfg` y orden de inicio:

```cfg
ensure oxmysql
ensure ox_lib
ensure es_extended
ensure ox_inventory
ensure ox_target
ensure burguerking
```

5. Ajusta coordenadas y configuraciones en `config.lua`:
   - `Config.Points`
   - `Config.JobName`
   - `Config.Burgers`
   - `Config.Supplies`

---

## Flujo de uso

### Cliente
1. Va al punto de pedido.
2. Elige hamburguesa, revisa ingredientes, paga y confirma.
3. Espera y retira en el punto de pickup cuando este "ready".

### Empleado
1. Abre tablet con `F5`.
2. Toma pedido pendiente.
3. Retira ingredientes de la despensa.
4. Cocina el pedido en el punto de cocina (progreso por pasos).
5. Pedido pasa a "listo para retiro".

### Jefe
1. Usa el punto de jefe.
2. Gestiona dinero de la caja.
3. Compra insumos para stock interno.

---

## Notas tecnicas

- El estado del pedido se sincroniza en tiempo real a empleados.
- El script cancela automaticamente pedidos antiguos pendientes/en preparacion al reiniciar (segun `Config.OrderExpireMinutes`).
- El item final entregado al cliente depende de la hamburguesa configurada en `Config.Burgers[*].item`.

---

## Recomendaciones (proxima iteracion)

- Integrar animaciones dedicadas por etapa de cocina.
- Agregar sistema de ticket impreso o pantalla para clientes.
- Integrar factura por empresa/sociedad de ESX si deseas contabilidad unificada.
- Agregar stock por sucursal si tienes multiples locales.

---

## Creditos

**Creador:** PaatoDev  
Implementacion base del recurso: Burguerking Job ESX Legacy
