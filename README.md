# CharacterWallpaper

Персонаж поверх экрана блокировки. При разблокировке он пружиной уезжает в позу на домашнем экране. Rootless, iOS 15/16, palera1n (iPhone 8, 8 Plus, X).

Картинку с прозрачным фоном положи на телефон:

`/var/jb/var/mobile/Library/CharacterWallpaper/character.png`

Стиль необязателен. В той же папке создай `config.plist` с ключом `style`:

- `shrink` — маленькая, справа внизу (так и будет, если файла нет)
- `slide` — наполовину за правым краем
- `peek` — снизу видна только верхняя часть

Пример:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>style</key>
    <string>shrink</string>
</dict>
</plist>
```

Сборка лежит в Actions, артефакт называется `CharacterWallpaper-deb`. Поставь `.deb` через Sileo или Filza и сделай respring.

Персонаж не ловит нажатия. Это слой поверх экрана, не между обоями и иконками, поэтому на домашнем экране поза маленькая или наполовину спрятана. Если SpringBoard упадёт, загрузись в безопасный режим и удали твик в Sileo.
