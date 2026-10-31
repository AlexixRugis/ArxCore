# Архитектура ArxCore

## SoC

```mermaid
flowchart LR
    subgraph core["ArxCore (RV32IM)"]
        IF["fetch_stage"]
        MEM["mem_stage / writeback_stage"]
    end

    DBG["debug_uart<br/>uart IP + debug_module"]
    HOST(["ПК: tools/uart_debug.py"]) <-->|"UART 115200 8E2"| DBG

    IF -->|"mem_req / mem_resp"| G0["mem_if_gate (sw[3])"]
    MEM -->|"mem_req / mem_resp"| G1["mem_if_gate (sw[3])"]

    G0 --> XB{{"crossbar 3 x 4"}}
    G1 --> XB
    DBG --> XB

    XB --> ROM["rom_slave<br/>ROM 256 КБ, 0x0000_0000<br/>altsyncram, порт B"]
    XB --> RAM["ram_slave<br/>RAM 128 КБ, 0x2000_0000<br/>altsyncram"]
    XB --> PER["peripherals<br/>0x4000_0000<br/>out_1, таймер"]
    XB --> AV["mem_if_to_avalon<br/>0x6000_0000"]
    AV --> JTAG["jtag_uart (Platform Designer)<br/>JTAG-UART, PIO"]

    DBG -.->|"halt / resume / soft reset"| core
```

Все соединения память ↔ ядро ↔ отладчик идут через одну пару интерфейсов
`mem_req_if` / `mem_resp_if` (`arx_core/src/common/mem_req_if.sv`, `mem_resp_if.sv`):

| Канал | Сигналы | Направление |
|---|---|---|
| запрос | `valid`, `ready`, `id`, `addr`, `we`, `be`, `wdata` | master → slave |
| ответ | `valid`, `ready`, `id`, `we`, `error`, `rdata` | slave → master |

Ответ приходит на каждый запрос, включая запись. Адрес байтовый, выровненный
на слово; ширина доступа задаётся `be`.

### Кроссбар (`src/bus/crossbar.sv`)

- Регион slave'а `n`: `(addr & MASKS[n]) == BASES[n]`; адрес вне карты
  обслуживает встроенный error-slave (`resp.error = 1`).
- Master держит запросы к одному slave, пока у него есть незавершённые;
  slave обслуживает одного master, пока у него есть незавершённые; выбор
  master'а на свободный slave — round-robin. Так ответы не переупорядочиваются
  без использования `id`.
- До `MAX_OUT` незавершённых запросов на master и на slave.

### Карта памяти

Адреса, номера slave'ов кроссбара и смещения регистров периферии заданы в
`src/bus/mem_map_pkg.sv`; их используют `top`, `peripherals` и тестбенчи.
Копии на стороне ПО: `software/arx_hal/linker.ld`, `syscalls.c`,
`software/tests/common/test_env.h`, `tools/refsim.py`.

| Адрес | Устройство | Примечание |
|---|---|---|
| `0x0000_0000` | ROM 256 КБ | код и `.rodata`; запись — только отладчиком (`WRITE_PROG`) |
| `0x2000_0000` | RAM 128 КБ | `.data`, `.bss`, куча, стек (`software/arx_hal/linker.ld`) |
| `0x4000_0000` | `out_1` | регистр вывода, на семисегментный индикатор |
| `0x4000_0004` | таймер | счётчик микросекунд (50 тактов на тик) |
| `0x4000_00F0` | `TEST_CTRL` | только симуляция: результат теста (`arx_core_tb`, `top_tb`) |
| `0x4000_00F4` | `TEST_CONSOLE` | только симуляция: вывод символа |
| `0x4000_0100` | `PERF_CTRL` | счётчики производительности: бит 0 — включены, запись бита 1 — обнулить |
| `0x4000_0104`… | счётчики | 10 × 32 бит, только чтение: `cycles`, `issue`, `stall_raw`, `stall_ex`, `stall_frontend`, `instret`, `redirect`, `mdu_wait`, `mem_wait`, `wb_wait` |
| `0x6000_0000` | JTAG-UART data | `altera_avalon_jtag_uart` |
| `0x6000_0004` | JTAG-UART control | `WSPACE` в битах 31:16 |
| `0x6000_0010` | PIO | светодиоды `LEDR[7:4]` |

### Отладчик (`src/debug_module`)

Пакет `[CMD][ID][LEN][DATA…]`, ответ `[STATUS][ID][LEN][DATA…]`.
Адреса в командах — big-endian, абсолютные.

| CMD | Команда | Данные |
|---|---|---|
| `0x00` | HALT | — |
| `0x01` | RESUME | — |
| `0x02` / `0x04` | READ_PROG / READ_DATA | адрес (4), длина (1) |
| `0x03` / `0x05` | WRITE_PROG / WRITE_DATA | адрес (4), байты |
| `0x06` | RESET | мягкий сброс ядра |
| `0x07` | GET_STATE | ответ: бит 0 — ядро остановлено |

Команды `*_PROG` и `*_DATA` выполняются одинаково: один `debug_mem_copier`
побайтово обращается в кроссбар от master'а отладчика (`req_ack_to_mem_if`).
`debug_uart` объединяет IP `uart`, задержку передачи (`valid_ready_delay`) и
`debug_module`.

Линия UART: 8 бит данных, even parity, **2 стоп-бита**. Приёмник
`altera_up_rs232` перезапускается только после полного кадра, поэтому с одним
стоп-битом длинные пакеты на 115200 бод постепенно теряют синхронизацию.

## Конвейер

```mermaid
flowchart LR
    IF["IF<br/>PC, BTB, запрос"] -->|"pc, epoch"| ID["ID<br/>ответ памяти, декодер,<br/>regfile, scoreboard"]
    IF -->|"ответы памяти (FIFO)"| ID
    ID --> EX["EX<br/>ialu, imdu,<br/>ветвления"]
    EX --> MEM["MEM<br/>запрос в память"]
    MEM --> WB["WB<br/>ответ памяти,<br/>запись в regfile"]

    EX -->|"обновление BTB (канал)"| IF
    EX -->|"redirect (канал)"| EP["redir_epoch_unit"]
    EP -->|"pc, epoch"| IF
    EP -.->|"epoch"| ID
    WB -.->|"запись rd"| ID
```

- Пересылок данных нет: `scoreboard` в Decode держит счётчик незавершённых
  записей на регистр, и Decode стоит, пока он не ноль у тех `rs1`/`rs2`,
  которые инструкция действительно читает (`ctrl_decoder` выставляет
  `rs1_used`/`rs2_used`; у LUI/AUIPC/JAL источников нет, у I-типа только
  `rs1`). Запись в `x0` декодируется как отсутствие записи и в scoreboard
  не учитывается.
- Следующий PC IF берёт из BTB (см. ниже); предсказание идёт с инструкцией
  (`pred_pc`). Ветвления и переходы вычисляются в EX, и там же для каждой
  инструкции фактический следующий PC сверяется с `pred_pc`. При расхождении
  redirect уходит по каналу valid/ready EX → `redir_epoch_unit` → IF, не
  дожидаясь, пока MEM примет инструкцию. `redir_epoch_unit` при передаче
  увеличивает эпоху и рассылает её в Decode, который отбрасывает инструкции
  старой эпохи. В IF у канала входной буфер на один переход. От ошибочно
  предсказанной инструкции в EX до новой инструкции в EX проходит 3 такта;
  верно предсказанный переход тактов не теряет.
- IF отправляет запрос в память и `{pc, epoch}` в ID независимо (fork);
  ответ памяти приходит отдельным потоком через FIFO и декодируется в ID
  без промежуточного регистра. Каждой записи ID соответствует ровно один
  ответ: запись устаревшей эпохи не уходит в EX, но дожидается своего
  ответа и забирает его из FIFO.
- Загрузка/сохранение: MEM выдаёт запрос, WB ждёт ответ. Запросы в полёте
  могут перекрываться, ответы приходят по порядку.
- Деление многотактное (33 такта), умножение комбинационное.

### Branch target buffer

`units/btb.sv` — кеш прямого отображения `pc → следующий PC` внутри `fetch_stage`,
`BTB_ENTRIES` записей (`arx_core_config_pkg`, степень двойки). Тег полный, данные
без резета (блочная память), биты valid — на регистрах.

- Чтение синхронное: BTB читается вместе с загрузкой нового PC, поэтому
  предсказание готово в следующем такте и не меняется, пока PC в стадии.
  Попадание — следующим берётся цель, промах — `pc + 4`.
- В BTB хранятся только выполненные переходы, отдельного предсказателя
  направления нет: попадание означает «переход будет», а его отмена удаляет
  запись. Цикл из N итераций даёт две ошибки на проход: вход и выход.
- Обновление — канал EX → BTB, третий выход выходного fork в EX; срабатывает
  вместе с redirect только при ошибке: перешли — записать цель, не перешли —
  удалить запись. При верном предсказании BTB не меняется.
- Устаревшая запись (например, код переписан отладчиком без сброса) опасна
  только потерей тактов: проверяется каждая инструкция, включая не-переходы.
  Сброс очищает все записи.

### Шаблон стадии

Стадия — граф из входного регистра и эластичных примитивов (`common/el_*`),
соединённых каналами valid/ready. Префикс `el_` — elastic; названия
примитивов следуют терминологии синхронных эластичных схем (Cortadella,
Kishinevsky, «SELF: Synchronous Elastic Flow»): буфер — elastic buffer,
fork / join / merge — эластичные контроллеры. Регистр стадии — `el_buf`
(одна инструкция; условий ожидания в нём нет — их задают примитивы после
регистра):

```systemverilog
el_buf i_buf (
    .clk, .arstn,
    .up_valid_i(up_valid_i),    .up_ready_o(up_ready_o),
    .down_valid_o(stage_valid), .down_ready_i(stage_ready),
    .load_o(load), .valid_o(valid)
);

always_ff @(posedge clk) if (load) data_ff <= up_data_i;
```

Примитивы передают только рукопожатие (`el_buf` хранит только valid);
данные потребители берут из источника напрямую:

| Модуль | Назначение |
|---|---|
| `el_buf` | elastic buffer: регистр на одну запись, `up_ready = ~valid \| down_ready` |
| `el_fork` | eager fork: токен уходит на все выходы из маски `en_i`, каждый выход принимает его независимо, вход освобождается, когда приняли все |
| `el_join` | join: выход есть, когда есть токены на всех входах из маски `en_i`; входы забираются вместе с выходом |
| `el_demux` | токен уходит на один выход по `sel_i` |
| `el_merge` | на выход уходит один из входов с токеном, младший индекс в приоритете; `sel_o` выбирает данные; пока выход ждёт `ready`, выбор зафиксирован |

| Стадия | Граф |
|---|---|
| IF | канал redirect → `fifo` на 1 → merge {redirect, предсказанный PC из BTB} → join с `fetch_en` (halt) → регистр PC → fork {запрос в память, `{pc, epoch, pred_pc}` в ID} |
| ID | регистр `{pc, epoch}` + ответ памяти → join → demux по эпохе: устаревшая → сброс, текущая → join с «операнды готовы» (scoreboard) → EX |
| EX | регистр → fork {MDU (только MDU-операции), обход} → join {обход, результат MDU} → fork {MEM, redirect и обновление BTB (только при ошибке предсказания)}; внутри `imdu`: demux по операции → {делитель, join с «делитель свободен» → умножитель} → merge |
| MEM | регистр → fork {запрос в память (только load/store), WB} |
| WB | регистр + ответ памяти (только load/store) → join → запись в regfile |

### Модули ядра

| Каталог | Модули |
|---|---|
| `stages/` | `fetch_stage`, `decode_stage`, `exec_stage`, `mem_stage`, `writeback_stage` |
| `units/` (ID) | `insn_decoder` (поля инструкции), `ctrl_decoder` (управляющие сигналы `insn_ctrl_t`), `reg_file`, `scoreboard` |
| `units/` (EX) | `operand_mux`, `ialu`, `imdu` (`imul`, `idiv`), `branch_unit` (условие перехода и адрес) |
| `units/` (MEM/WB) | `mem_op_req_decoder`, `mem_op_resp_decoder` |
| `units/` (IF) | `btb` |
| `units/` (ядро) | `redir_epoch_unit`, `halt_ctrl` |
| `common/` | `el_buf`, `el_fork`, `el_join`, `el_demux`, `el_merge`, `fifo`, `mem_req_if`, `mem_resp_if` |

### Счётчики производительности

Ядро выдаёт события `dbg_perf` (`perf_t`), `perf_counters` в `peripherals`
считает их, пока счётчики включены и ядро не остановлено. Каждый такт
классифицируется на границе ID → EX ровно одним из четырёх способов, так что
`issue + stall_raw + stall_ex + stall_frontend = cycles`:

| Счётчик | Такт, когда |
|---|---|
| `issue` | инструкция уходит из ID в EX |
| `stall_raw` | ID ждёт регистр-источник (scoreboard) |
| `stall_ex` | ID готов, EX не принимает (MDU, память дальше по конвейеру) |
| `stall_frontend` | в ID нечего выдать: ждёт инструкцию из памяти или отбрасывает старую эпоху после перехода |

Дополнительно: `instret` (инструкции, покинувшие WB), `redirect` (ошибки предсказания PC),
`mdu_wait`, `mem_wait`, `wb_wait` (такты ожидания в EX, MEM, WB). Читать
согласованно — остановив счётчики (`arx_perf_stop`, `uart_debug.py --perf`
делает это сам).

Отладочные выходы `arx_core`: `dbg_x[18]` (регистры x0–x17) и `dbg_pipe`
(`dbg_pipe_t`: PC и valid каждой стадии), `dbg_commit` (`commit_t`: инструкция,
покидающая WB, — PC, `rd`, значение; для трассы коммитов), `dbg_perf`
(события для счётчиков производительности).

Порты стадий: `up_valid_i / up_ready_o / up_data_i` (от предыдущей) и
`down_valid_o / down_ready_i / down_data_o` (к следующей). Структуры данных
между стадиями — `arx_core/src/include/pipeline_pkg.sv`.

> `docs/ArxCore.drawio` — исходная диаграмма; страница SoC в ней описывает
> старую шину (Memory Interconnect, Load Store Unit) и не обновлена.
