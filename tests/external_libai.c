/* SPDX-License-Identifier: Apache-2.0 */
#include "provider.h"
int main(void)
{
    return ide_provider_result_message(IDE_PROVIDER_INVALID) == NULL;
}
