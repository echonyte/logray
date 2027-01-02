[English](README.md) | Русский

# logray

<img width="800" height="400" alt="logray_demo" src="https://github.com/user-attachments/assets/73456bfe-9006-4d47-b5c4-500bcabf8949" />

Консольный просмотрщик логов со встроенным редактором на x86-64 Flat Assembler (FASM).
Файлы открываются только для чтения, пока не включён режим редактирования и изменения не сохранены.
Один `.exe` ~88 КБ на Windows (`KERNEL32.DLL` + `USER32.DLL`) и один статический ELF64-бинарник ~85 КБ на Linux (без libc).
Нужна Windows 10/11 (x64) или Linux (x86-64).
Проверено на логах 1-10 ГБ (106M строк): 1 ГБ открывается за ~380 мс из кэша ОС (на холодную упирается в диск), ~27 МБ RAM.

## Запуск

```text
logray app.log
logray -f -q ERROR app.log
journalctl -f | logray
logray -h | --version
```

## Клавиши

Горячие клавиши привязаны к физическим позициям (работают и на неанглийской раскладке).

### Просмотр

| Клавиша | Действие |
|---|---|
| `j` / `k` / Стрелки / Колесо | Вверх / вниз (`Ctrl+Up/Down`: +-10) |
| `h` / `l` / `Left` / `Right` | Скролл +-8 колонок / курсор (`Ctrl`: слово; `Shift`: выделить) |
| `g` / `G` / `Ctrl+Home` / `Ctrl+End` | Начало / конец файла |
| `/` или `Ctrl+F` | Поиск / фильтр: слова, `-минус`, `"фраза"`, `key=val`, `-key=val` |
| `Tab` | `All` / `Filter` (в полях ввода - автодополнение пути) |
| `n` / `N` / `F3` / `Shift+F3` | Следующее / предыдущее совпадение (`e`/`E`: ошибка; `w`/`W`: warn) |
| `f` / `Shift+F` / `[Tail]` | Живой хвост (`Shift+F` держит хвост с фильтром) |
| `c` / `a` / `s` / `i` / `b` | Регистр / ANSI strip или raw / подсветка / инспектор / bell-алерт в tail |
| `Ctrl+C` / `y` / `Ctrl+A` | Копировать выделение или строку / строку / выделить всё |
| `x` / `o` / `Ctrl+O` / `Ctrl+G` | Экспорт / открыть файл / перейти к строке |
| `F4` / `Ctrl+E` / `Ctrl+N` | Редактировать файл / новый пустой файл |
| `Esc` / `q` / `Ctrl+Q` | Снять выделение или фильтр / закрыть файл, затем выйти / выход |

Мышь: клик по скроллбару и `[ERR]`/`[WRN]`/`[INF]`/`[Tail]` сверху; в инспекторе ЛКМ включает поле, ПКМ исключает. На стартовом экране: `1`-`5` открывает недавние файлы.

### Редактирование

- `F4` / `Ctrl+E` (или клик по `[EDIT]`): назад в просмотр
- `Ctrl+S`: сохранить (`Tab` дополняет путь, `Ctrl+L` LF/CRLF, `Ctrl+B` BOM, `Ctrl+A` очистка ANSI, `Ctrl+U` очистка поля)
- `Ctrl+Z` / `Ctrl+Y`: отмена / повтор
- `Ctrl+X` / `Ctrl+C` / `Ctrl+V`: вырезать / копировать / вставить (Linux: OSC 52 при копировании; вставка из терминала - `Ctrl+Shift+V`)
- `Ctrl+D` / `Ctrl+K` / `Ctrl+W`: дублировать / удалить строку / удалить слово
- Та же навигация, выделение (включая двойной клик), `Ctrl+F`/`F3`, `Ctrl+G`, `Ctrl+O`, `Ctrl+N`, `Ctrl+Q`

## Примечания

- Недавние файлы: `%APPDATA%\logray\recent.txt` (Windows), `$XDG_CONFIG_HOME/logray/recent.txt` или `~/.config/logray/recent.txt` (Linux).
- Поток из `stdin` пишется во временный файл (до 2 ГБ) и удаляется при закрытии.
- Для английских или ISO-дат в `journalctl`: `LC_ALL=C journalctl -u ssh -f | logray` или `-o short-iso`.
- Построчная подсветка синтаксиса для логов (journalctl, syslog, ISO, logfmt), JSON, YAML, TOML/INI и XML (переключение по `s`).

## Установка

Готовые бинарники и `.deb`-пакеты лежат в [Releases](https://github.com/echonyte/logray/releases).

Linux (статический бинарник):

```bash
wget -qO /tmp/logray https://github.com/echonyte/logray/releases/latest/download/logray \
  && chmod +x /tmp/logray \
  && sudo mv /tmp/logray /usr/local/bin/logray
```

Debian / Ubuntu (`.deb`):

```bash
wget -qO /tmp/logray.deb https://github.com/echonyte/logray/releases/download/v1.1.0/logray_1.1.0_amd64.deb \
  && sudo dpkg -i /tmp/logray.deb \
  && rm -f /tmp/logray.deb
```

Windows (PowerShell):

```powershell
Invoke-WebRequest https://github.com/echonyte/logray/releases/latest/download/logray.exe -OutFile logray.exe
```

## Сборка

Нужен `fasm` 1.73+.

```bash
fasm src/build_tui_win64.asm build/logray.exe
fasm src/build_tests_win64.asm build/logray_tests.exe

fasm src/build_tui_lin64.asm build/logray
fasm src/build_tests_lin64.asm build/logray_tests
```

На Linux: `make lin64`, `make tests`, `make deb` (или `python3 scripts/build_deb.py`).

## Лицензия

Бесплатно для личного и коммерческого использования (только официальная неизменённая версия). Пакетные менеджеры с неизменёнными официальными релизами и PR разрешены; без распространения третьим лицам, независимых форков, изменённых сборок и смены бренда. См. [LICENSE.txt](LICENSE.txt).
