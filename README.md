# my-topbar

Barra superior para Windows feita no [Zebar](https://github.com/glzr-io/zebar): relógio, mídia em reprodução, volume, uso de CPU/MEM, workspaces do GlazeWM e popups de monitor, calendário e relógio mundial. Visual com Nerd Fonts e ícones customizados.

![preview](resources/preview-image-1.png)

## Widgets

### `vanilla`

Barra simples, sem integração com gerenciador de janelas.

### `with-glazewm`

For use with [GlazeWM](https://github.com/glzr-io/glazewm).

### `with-komorebi`

For use with [Komorebi](https://github.com/LGUG2Z/komorebi).

## Popup de monitor (ícone entre o sino e o desligar)

Mostra marca/modelo, resolução, taxa de atualização e PPI; permite trocar o
tamanho do texto da barra (9-16px) e a resolução.

- `scripts\monitor.ps1` lê os monitores (EnumDisplayDevices/EnumDisplaySettings,
  PPI via EDID do WMI) e aplica resolução / TextScaleFactor.
- `scripts\monitor-server.js` expõe isso em `http://127.0.0.1:6129`
  (`/monitors`, `/resolution`, `/barsize`); é iniciado por
  `zebar-ensure-running.ps1`.
- `monitor-popup.html` é o painel; `scripts\open-monitor.ps1` abre e traz para
  a frente (via `scripts\popup-front.ps1`).

A escala do Windows (DPI por monitor) não é alterada pelo painel: o Windows
exige sair da conta, então o botão abre Configurações → Vídeo.
