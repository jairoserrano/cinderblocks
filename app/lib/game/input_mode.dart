/// Familia de mando en uso. remote = mando a distancia de TV (cruceta, aceptar y volver).
enum InputMode { keyboard, touch, gamepad, remote }

/// Pedidos que llegan de teclado o mando y atiende la interfaz (abrir pausa, inventario, moverse por la barra…).
enum UiCommand {
  // Con un menú abierto, el mando mueve la selección.
  up,
  down,
  left,
  right,
  accept,

  // En la partida.
  pause,
  back,
  nextTab,
  previousTab,
  quests,
  inventory,
  nextSlot,
  previousSlot,
  toggleRemove,
  slot1,
  slot2,
  slot3,
  slot4,
  slot5,
  slot6,
  slot7,
  slot8,
  slot9,
}
