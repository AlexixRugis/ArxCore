/* Карта памяти общая с arx_hal; дополнительно отбрасываем секции
   раскрутки стека из libgcc, которые иначе налезают на LMA .sdata. */
INCLUDE linker.ld

SECTIONS
{
    /DISCARD/ : { *(.eh_frame) *(.eh_frame_hdr) }
}
