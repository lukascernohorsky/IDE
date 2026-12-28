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
    CHECK(!activate(&s) && !edit_entry(&s, 'a'));
    CHECK(!memcmp(s.rows, form_rows, sizeof(s.rows)));
#else
    CHECK(CONTROL_COUNT == 6 && s.focus == 0);
    CHECK(!activate(&s) && !entry_focused(&s));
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
