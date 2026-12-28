/* SPDX-License-Identifier: Apache-2.0 */
/* Use the actual generated state implementation without a terminal backend. */
#define IDE_TUI_DUMP_ONLY 1
#define IDE_TUI_STATE_TEST 1
#define main generated_main
#include "form.c"
#undef main

#define CHECK(condition) do { if (!(condition)) { \
    fprintf(stderr, "Generated TUI state check failed at %d\n", __LINE__); \
    return 1; } } while (0)

int main(void)
{
    struct form_state s;
    init_state(&s);
#ifdef IDE_TUI_NO_FOCUS_FIXTURE
    CHECK(s.focus == -1 && !entry_focused(&s));
    CHECK(!navigate(&s, 1) && !navigate(&s, -1));
    CHECK(!activate(&s) && !edit_entry(&s, 'a') && !move_choice(&s, 1));
    CHECK(!memcmp(s.rows, form_rows, sizeof(s.rows)));
#elif defined(IDE_TUI_SCROLL_FIXTURE)
    CHECK(CONTROL_COUNT == 4 && CHOICE_COUNT == 9 && s.focus == 0);
    CHECK(!activate(&s) && !entry_focused(&s));
    CHECK(s.selections[0] == 2 && s.tops[0] == 1 && controls[0].visible == 2);
    CHECK(!wmemcmp(s.rows[1], L"  Beta longer", 13));
    CHECK(move_choice(&s, 1) && s.tops[0] == 2 && !wmemcmp(s.rows[2], L"> D    ", 7));
    CHECK(move_choice(&s, 1) && s.tops[0] == 3 && !wmemcmp(s.rows[2], L"> Epsilon", 9));
    CHECK(!move_choice(&s, 1));
    CHECK(move_choice(&s, -1) && s.tops[0] == 3 && !wmemcmp(s.rows[1], L"> D", 3));
    CHECK(move_choice(&s, -1) && move_choice(&s, -1) && move_choice(&s, -1));
    CHECK(s.tops[0] == 0 && s.selections[0] == 0 && s.rows[1][2] == 0x010c);
    CHECK(!move_choice(&s, -1));
    CHECK(navigate(&s, 1) && s.focus == 2 && edit_entry(&s, 'Z'));
    CHECK(navigate(&s, 1) && s.focus == 3 && s.tops[3] == 1);
    CHECK(move_choice(&s, -1) && s.tops[3] == 0 && !wmemcmp(s.rows[7], L"> First ", 8));
    CHECK(navigate(&s, 1) && s.focus == 0 && s.tops[0] == 0);
    CHECK(s.selections[1] == 0 && s.tops[1] == 0 && s.rows[4][0] == '>');
    CHECK(!wmemcmp(form_rows[2], L"> Gamma", 7) && form_rows[5][2] == ' ');
#elif defined(IDE_TUI_CHOICE_FIXTURE)
    CHECK(CONTROL_COUNT == 3 && s.focus == 0 && s.selections[0] == 1);
    CHECK(s.rows[1][0] == ' ' && s.rows[2][0] == '>' && s.rows[3][0] == ' ');
    CHECK(move_choice(&s, 1) && s.rows[2][0] == ' ' && s.rows[3][0] == '>');
    CHECK(!move_choice(&s, 1) && !move_choice(&s, 0));
    CHECK(move_choice(&s, -1) && move_choice(&s, -1));
    CHECK(s.selections[0] == 0 && s.rows[1][0] == '>' && !move_choice(&s, -1));
    CHECK(!activate(&s) && !edit_entry(&s, 'x'));
    CHECK(navigate(&s, 1) && s.focus == 2 && entry_focused(&s));
    CHECK(!move_choice(&s, 1) && edit_entry(&s, 'B'));
    CHECK(navigate(&s, -1) && s.focus == 0 && s.selections[0] == 0);
    CHECK(s.selections[1] == 0 && s.rows[5][0] == '>');
    CHECK(form_rows[2][0] == '>' && form_rows[7][2] == ' ');
#else
    CHECK(CONTROL_COUNT == 6 && s.focus == 0);
    CHECK(!activate(&s) && !entry_focused(&s) && !move_choice(&s, 1));
    CHECK(navigate(&s, 1) && s.focus == 2);
    CHECK(activate(&s) && s.rows[3][1] == 'x');
    CHECK(s.rows[2][1] == ' ');
    CHECK(activate(&s) && s.rows[3][1] == ' ');
    CHECK(navigate(&s, 1) && s.focus == 3);
    CHECK(navigate(&s, 1) && s.focus == 4);
    CHECK(activate(&s) && s.rows[4][1] == ' ' && s.rows[5][1] == '*');
    CHECK(navigate(&s, 1) && s.focus == 5 && entry_focused(&s));
    CHECK(!edit_entry(&s, 127) && !edit_entry(&s, 0x301));
    for (int i = 0; i < 6; ++i) CHECK(edit_entry(&s, 'a' + i));
    CHECK(!edit_entry(&s, 'z') && !wmemcmp(s.rows[6], L"> abcdef", 8));
    CHECK(edit_entry(&s, 127) && edit_entry(&s, 'q'));
    CHECK(!wmemcmp(s.rows[6], L"> abcdeq", 8) && s.rows[6][8] == ' ');
    CHECK(edit_entry(&s, 127) && edit_entry(&s, 0x010d));
    CHECK(s.rows[6][7] == 0x010d && s.lengths[s.focus] == 6);
    CHECK(!edit_entry(&s, 0x4e2d));
    CHECK(navigate(&s, 1) && s.focus == 0);
    CHECK(navigate(&s, -1) && s.focus == 5);
    CHECK(navigate(&s, -1) && s.focus == 4);
    CHECK(navigate(&s, -1) && s.focus == 3);
    CHECK(navigate(&s, -1) && s.focus == 2);
    CHECK(navigate(&s, -1) && s.focus == 0);
    CHECK(!wmemcmp(form_rows[6], L">       ", 8)); /* Original design unchanged. */
#endif
    puts("STANDALONE_TUI_STATE_OK");
    return 0;
}
