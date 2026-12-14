# GroupBeacon — маяк группы для WoW Forever

Поддерживаемая игра: **World of Warcraft Forever** (1.60.1, `## Interface: 16001`).

CurseForge: https://www.curseforge.com/wow/addons/groupbeacon

Радар показывает сопартийцев вокруг тебя. Верх круга соответствует направлению персонажа. Цветные точки отмечают позиции, инициалы рядом помогают различать игроков. Череп обозначает погибшего союзника. У расстояния «+» означает, что вы расходитесь, «−» — сближаетесь.

Открой `/маяк`, чтобы настроить интерфейс.

- Выбери сопартийца в цель, нажми «В избранное» для увеличенной метки или задай цвет из палитры. Повторное нажатие снимает выделение. «Цвет класса» отменяет персональный цвет.
- Перетащи плашки «Радар» и «Стрелки», пока открыты настройки. Размеры радара, баблов и стрелок регулируются отдельно. Непрозрачность общая. При включённом автомасштабе дальние баблы крупнее ближних.
- Выбери дальность от 50 до 200 ярдов с шагом 10. По умолчанию она равна 200. За границей метка пропадает и возвращается на три ярда ближе, чтобы не мигать.

Как выглядят маяки:
- над каждым из группы — **бабл с ником** в цвете класса и **значком класса в кружочке**, виден сквозь стены;
  в бабле дистанция, полоска здоровья, метка рейда и корона лидера. Бабл встаёт на место таблички Blizzard
  (её аддон прячет) — на союзнике одна табличка, а не две;
- если табличка недоступна или ушла за экран, значок класса появляется сверху. Стрелка показывает направление относительно персонажа. В настройках можно включить ник и расстояние или вернуть стрелки по краям экрана;
- **значок у миникарты**: ЛКМ — настройки, ПКМ — вкл/выкл, перетаскиванием двигается по краю карты.

Таблички дружественных игроков аддон включает только пока ты в группе. Если ты сам их не включал,
таблички чужих игроков остаются невидимыми — помечается только группа.

Аддон нужен только тому, кто хочет видеть остальных.

![GroupBeacon: баблы над группой и стрелки за кадром](docs/images/screenshot-ru.jpg)

> Картинка — иллюстрация: фон нарисован нейросетью, поверх наложен интерфейс аддона
> (`tools/make_screenshot.py`). Настоящий игровой скриншот добавим после проверки в игре.

## Установка
Скопируй папку `GroupBeacon` в:
- Windows: `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\`
- Mac: `/Applications/World of Warcraft/_forever_/Interface/AddOns/`

## Команды
- `/маяк` или `/beacon` — окно настроек
- `/маяк test` — бабл на текущей цели, тестовая стрелка и точка на радаре (проверить вид в соло)
- `/маяк on` / `/маяк off` — включить / выключить (off возвращает твои настройки табличек)
- `/маяк minimap` — показать / спрятать значок у миникарты
- `/маяк debug` — версия аддона и что он видит по каждому из группы (дистанция, угол, бабл, табличка Blizzard, режим) —
  пришли вывод, если что-то не так. Версия также пишется в чат при входе.
- `/маяк reset` — сбросить настройки

## Ограничения игры
- В подземельях и рейдах игра запрещает аддонам трогать таблички союзников — баблов там нет
  (стандартные ники Blizzard остаются).
- В бою и в инстансах игра может скрывать координаты — тогда стрелки и точки радара недоступны.
- Для точной привязки нужна табличка игры. У мелкого имени вдали может не быть доступной аддону таблички. При свободном вращении камеры стрелки ориентируются по персонажу.

## Разработка и релиз
- Код аддона лежит в корне репозитория (`GroupBeacon.toc` + `*.lua` + `Media/`).
- Интерфейс WoW Forever: `## Interface: 16001`, папка игры `_forever_`.
- Текстуры `Media/*.tga` генерирует `tools/gen_media.py`.
- Логотип `docs/images/logo.png` (400×400) — уменьшенный `docs/images/src/logo-ring.png`, нарисован Codex CLI (imagegen);
  запасные варианты: `logo-lighthouse.jpg`, `logo-pin.jpg`.
- Скриншоты `docs/images/screenshot-*.jpg` собирает `tools/make_screenshot.py` (нужен Pillow): фон из `docs/images/src/scene-*.jpg`
  (Codex imagegen) + баблы и стрелки по раскладке из `tools/screenshots/*.json`:
  ```sh
  python tools/make_screenshot.py docs/images/src/scene-night.jpg tools/screenshots/night-ru.json docs/images/screenshot-ru.jpg
  python tools/make_screenshot.py docs/images/src/scene-autumn.jpg tools/screenshots/autumn-en.json docs/images/screenshot-en.jpg
  ```
- Собрать zip для релиза (кладётся в `dist/`, папка в `.gitignore`):
  ```sh
  git archive --format=zip --prefix=GroupBeacon/ -o dist/GroupBeacon-<версия>.zip HEAD -- . ':!tools' ':!docs' ':!.gitignore' ':!.pkgmeta'
  ```
- Тексты и настройки страницы на CurseForge лежат в [docs/curseforge.md](docs/curseforge.md).

---

## English
Name bubble with class icon, distance and a health bar above every group member (visible through walls; it takes
the place of Blizzard's own plate). When a bubble is unavailable, fixed icons at the top show direction relative to your character. Screen-edge arrows are optional.
Friendly plates are turned on only while you are in a group, and strangers' plates stay invisible unless you had
friendly plates on yourself. Options: `/beacon` or the minimap button. Test solo: `/beacon test`.
Diagnostics: `/beacon debug`. Minimap button on/off: `/beacon minimap`. Drag the radar and arrow handles with options open. Target an ally to pick a color or favorite.
The radar faces your character’s heading. A plus means farther away, a minus means closer.
The range defaults to 200 yards (adjustable from 50 to 200). Markers return three yards inside the limit.

![GroupBeacon preview](docs/images/screenshot-en.jpg)

Textures in `Media/` are generated by `tools/gen_media.py`; the logo and preview images live in `docs/images/` (preview = AI-painted scene + addon UI overlay from `tools/make_screenshot.py`). License: MIT.
