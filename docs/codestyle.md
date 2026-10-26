# Стиль кода

Правила для RTL (`arx_core/src`, `src`). Тестбенчи желательно писать так же.
Сгенерированные IP (`uart/`, `jtag_uart/`, `rom.v`, `ram.v`) не правятся
вручную.

## Форматирование и lint

- Форматирование — `verible-verilog-format` с настройками по умолчанию
  (отступ 2 пробела, строка до 100 символов, выравнивание портов и
  объявлений). В VS Code он подключён как форматтер расширения
  `veriloghdl`.

  ```bash
  verible-verilog-format --inplace $(find arx_core/src src -name "*.sv")
  ```

- Lint — `verible-verilog-lint`, конфигурация в `.rules.verible_lint`
  (имена параметров в `ALL_CAPS`):

  ```bash
  verible-verilog-lint --rules_config_search $(find arx_core/src src -name "*.sv")
  ```

  Известные отступления: `case` без `default` в `debug_mem_copier` и
  `packet_parser`; метки generate без `g_` в `fifo`; параметры без типа в
  `valid_ready_delay`; две строки длиннее 100 символов в `decode_stage` и
  `exec_stage`.

## Файлы и модули

- Один модуль (пакет, интерфейс) на файл, имя файла = имя модуля.
- Пакеты — в `arx_core/src/include/`, суффикс `_pkg`. Интерфейсы — `*_if`.
- Все имена — модулей, файлов, каталогов, пакетов, экземпляров, сигналов —
  в `snake_case`. Стадии конвейера — `<имя>_stage`. Исключения: параметры и
  константы (`ALL_CAPS`), шаблонный `DE1_SOC_golden_top` и сгенерированные IP.
- Новый файл ядра добавляется в `arx_core/src/files.f` (порядок компиляции:
  пакеты → интерфейсы → листовые модули → стадии → `arx_core`), файл SoC — в
  `src/files.f`. Оба списка используют скрипты тестов (`vlog -F`); в
  `DE1_SOC_golden_top.qsf` файлы перечисляются в том же порядке.
- Раскладка: в ядре `common/` (общие блоки и интерфейсы), `units/`
  (функциональные блоки), `stages/` (стадии); в SoC `bus/`, `periph/`,
  `debug_module/`.

## Имена

| Что | Правило | Пример |
|---|---|---|
| вход / выход модуля | суффикс `_i` / `_o` | `redir_i`, `busy_o` |
| порты стадии | `up_*` от предыдущей, `down_*` к следующей | `up_valid_i`, `down_ready_i` |
| регистр | суффикс `_ff` | `valid_ff`, `pc_ff` |
| следующее значение регистра | суффикс `_next` | `pc_next` |
| параметр, `localparam` | `ALL_CAPS` | `XLEN`, `EPOCH_WIDTH` |
| тип перечисления | суффикс `_e` | `alu_op_e`, `state_e` |
| структура | суффикс `_t` | `id2ex_t`, `reg_wb_t` |
| состояния автомата | префикс `S_` | `S_IDLE`, `S_BUSY` |
| метка generate | префикс `g_` | `g_m`, `g_s` |
| экземпляр | `i_` + назначение | `i_ctrl`, `i_decode` |

Тактовый сигнал — `clk`, сброс — `arstn` (асинхронный, активный 0). В
`fifo` и `crossbar` исторически `rst_n`, в `crossbar` регистры с `_q`.

## Код

- Только `logic`; `always_ff` для регистров, `always_comb` для комбинационной
  логики (со значениями по умолчанию в начале блока, без латчей).
- Регистры со сбросом:

  ```systemverilog
  always_ff @(posedge clk or negedge arstn) begin
    if (~arstn) begin
      valid_ff <= 1'b0;
    end else if (load) begin
      valid_ff <= up_valid_i;
    end
  end
  ```

  Регистры данных без сброса — `always_ff @(posedge clk)`. Не писать
  `negedge arstn` в списке чувствительности без ветки сброса.
- `case` — с `default` или с `unique`, если перечислены все значения.
- Данные между стадиями — `typedef struct packed` из `pipeline_pkg`.
- Комментарии в коде (RTL, C, ассемблер, скрипты) — на английском, коротко
  и только там, где они добавляют информацию: зачем, а не что. Не пересказывать
  код. Крупные блоки модуля разделяются заголовками `// STAGE REGISTER`,
  `// OUT ASSIGNMENTS` и линией `// -----------`.

### Ограничения Quartus Prime Standard

Questa и Verilator это принимают, Quartus — нет:

- импорт пакетов — только в заголовке модуля и **одним** оператором:

  ```systemverilog
  module exec_stage
    import arx_core_config_pkg::*, pipeline_pkg::*;
  (
  ```

  Несколько `import` подряд в заголовке и импорты на уровне файла не
  использовать;
- `genvar` объявляется отдельно, не в заголовке `for`:

  ```systemverilog
  genvar gm;
  generate
    for (gm = 0; gm < M; gm++) begin : g_m
      ...
    end
  endgenerate
  ```

## Рукопожатия и шина

- valid/ready: передача в такте `valid & ready`; пока `valid & ~ready`,
  данные не меняются; `valid` не должен зависеть от `ready`.
- Не создавать комбинационных цепочек `ready` через несколько модулей
  в обе стороны: `ready` ответа памяти не должен зависеть от готовности
  конвейера (пример — `fifo` с `FULL_PASS_EN(0)` в Fetch). После сборки в
  Quartus проверять отсутствие предупреждения `332125` (combinational loop).
- Память и устройства — через `mem_req_if` / `mem_resp_if`: ответ на каждый
  запрос (включая запись), адрес байтовый, ширина доступа — `be`.
- Стадия конвейера строится по шаблону `pipe_stage_ctrl`
  (см. [architecture.md](architecture.md#шаблон-стадии)): стадия задаёт
  только `stall` и `flush`.

## Коммиты

Короткий заголовок в формате `область: что сделано` (`pipeline: …`, `soc: …`,
`fix(idiv): …`, `tests: …`, `docs: …`), в теле — зачем и что проверено.
Форматирование — отдельным коммитом (`style: …`). Перед коммитом RTL —
регрессия (см. [testing.md](testing.md)).
