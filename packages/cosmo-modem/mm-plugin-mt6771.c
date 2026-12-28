/* -*- Mode: C; tab-width: 4; indent-tabs-mode: nil; c-basic-offset: 4 -*- */
/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * ModemManager plugin for the modem built into MediaTek's MT6771, behind the
 * kernel driver md1-mt6771 (Cosmo Communicator).
 *
 * ModemManager's generic support can switch such a modem on, but has no
 * command to switch its radio off: "disabled" would leave it on the network.
 * This adds flight mode (AT+CFUN=4), and makes switching on report a failure
 * instead of ignoring it.
 *
 * It also keeps ModemManager from asking for the locks of the phone and SIM
 * card one by one (AT+CLCK="PN",2 and so on). Without a SIM card the modem's
 * program crashed during these questions. A PIN is still asked for.
 *
 * When its radio goes off, the modem says NO CARRIER by itself just before the
 * OK. ModemManager would take that for the answer, a failure. Mobile data on
 * this modem never runs over the command port, so the words are dropped.
 *
 * It is built against ModemManager's own sources, of the same version as the
 * ModemManager that loads it: see build-plugin in this directory.
 */

#define _GNU_SOURCE
#include <config.h>
#include <string.h>
#include <glib.h>
#include <gmodule.h>

#define _LIBMM_INSIDE_MM
#include <libmm-glib.h>

#include "mm-base-modem-at.h"
#include "mm-broadband-modem.h"
#include "mm-iface-modem.h"
#include "mm-iface-modem-3gpp.h"
#include "mm-log-object.h"
#include "mm-plugin-common.h"
#include "mm-serial-parsers.h"

/*****************************************************************************/
/* The modem */

#define MM_TYPE_BROADBAND_MODEM_MT6771 (mm_broadband_modem_mt6771_get_type ())
GType mm_broadband_modem_mt6771_get_type (void);

typedef struct {
    MMBroadbandModem parent;
} MMBroadbandModemMt6771;

typedef struct {
    MMBroadbandModemClass parent;
} MMBroadbandModemMt6771Class;

static void iface_modem_init (MMIfaceModemInterface *iface);
static void iface_modem_3gpp_init (MMIfaceModem3gppInterface *iface);

G_DEFINE_TYPE_EXTENDED (MMBroadbandModemMt6771, mm_broadband_modem_mt6771, MM_TYPE_BROADBAND_MODEM, 0,
                        G_IMPLEMENT_INTERFACE (MM_TYPE_IFACE_MODEM, iface_modem_init)
                        G_IMPLEMENT_INTERFACE (MM_TYPE_IFACE_MODEM_3GPP, iface_modem_3gpp_init))

static gboolean
power_finish (MMIfaceModem  *self,
              GAsyncResult  *res,
              GError       **error)
{
    return !!mm_base_modem_at_command_finish (MM_BASE_MODEM (self), res, error);
}

/* The radio goes off, the SIM card and the command port stay usable */
static void
modem_power_down (MMIfaceModem        *self,
                  GAsyncReadyCallback  callback,
                  gpointer             user_data)
{
    mm_base_modem_at_command (MM_BASE_MODEM (self), "+CFUN=4", 20, FALSE, callback, user_data);
}

static void
modem_power_up (MMIfaceModem        *self,
                GAsyncReadyCallback  callback,
                gpointer             user_data)
{
    mm_base_modem_at_command (MM_BASE_MODEM (self), "+CFUN=1", 20, FALSE, callback, user_data);
}

static void
iface_modem_init (MMIfaceModemInterface *iface)
{
    iface->modem_power_up = modem_power_up;
    iface->modem_power_up_finish = power_finish;
    iface->modem_power_down = modem_power_down;
    iface->modem_power_down_finish = power_finish;
}

static void
iface_modem_3gpp_init (MMIfaceModem3gppInterface *iface)
{
    iface->load_enabled_facility_locks = NULL;
    iface->load_enabled_facility_locks_finish = NULL;
}

/* May leave nothing: ModemManager then waits for the rest */
static gboolean
drop_no_carrier (gpointer   parser,
                 gpointer   user_data,
                 GString   *response,
                 GError   **error)
{
    static const gchar  words[] = "\r\nNO CARRIER\r\n";
    const gchar        *found;

    while ((found = g_strstr_len (response->str, response->len, words)))
        g_string_erase (response, found - response->str, strlen (words));
    return TRUE;
}

static void
setup_ports (MMBroadbandModem *self)
{
    MMPortSerialAt *port;
    gpointer        parser;

    MM_BROADBAND_MODEM_CLASS (mm_broadband_modem_mt6771_parent_class)->setup_ports (self);

    port = mm_base_modem_peek_port_primary (MM_BASE_MODEM (self));
    if (!port)
        return;
    parser = mm_serial_parser_v1_new ();
    mm_serial_parser_v1_add_filter (parser, drop_no_carrier, NULL);
    mm_port_serial_at_set_response_parser (port, mm_serial_parser_v1_parse, parser,
                                           mm_serial_parser_v1_destroy);
}

static void
mm_broadband_modem_mt6771_init (MMBroadbandModemMt6771 *self)
{
}

static void
mm_broadband_modem_mt6771_class_init (MMBroadbandModemMt6771Class *klass)
{
    MM_BROADBAND_MODEM_CLASS (klass)->setup_ports = setup_ports;
}

/*****************************************************************************/
/* The plugin */

#define MM_TYPE_PLUGIN_MT6771 mm_plugin_mt6771_get_type ()
MM_DEFINE_PLUGIN (MT6771, mt6771, Mt6771)

static MMBaseModem *
create_modem (MMPlugin     *self,
              const gchar  *uid,
              const gchar  *physdev,
              const gchar **drivers,
              guint16       vendor,
              guint16       product,
              guint16       subsystem_vendor,
              guint16       subsystem_device,
              GList        *probes,
              GError      **error)
{
    return MM_BASE_MODEM (g_object_new (MM_TYPE_BROADBAND_MODEM_MT6771,
                                        MM_BASE_MODEM_DEVICE,     uid,
                                        MM_BASE_MODEM_PHYSDEV,    physdev,
                                        MM_BASE_MODEM_DRIVERS,    drivers,
                                        MM_BASE_MODEM_PLUGIN,     mm_plugin_get_name (self),
                                        MM_BASE_MODEM_VENDOR_ID,  vendor,
                                        MM_BASE_MODEM_PRODUCT_ID, product,
                                        /* as the generic modem: a plain AT modem */
                                        MM_BASE_MODEM_DATA_NET_SUPPORTED, FALSE,
                                        MM_BASE_MODEM_DATA_TTY_SUPPORTED, TRUE,
                                        NULL));
}

/*
 * Whether this is the ModemManager the plugin was built for. The layout of its
 * classes depends on its series and its build options, while the version that
 * it compares by itself (MM_PLUGIN_MAJOR_VERSION) rarely changes. It offers
 * plugins no other way to learn its series, so look for it in the program.
 * If this returns FALSE, ModemManager goes on without the plugin.
 */
static gboolean
fits (void)
{
    g_autofree gchar *program = NULL;
    gsize             size;
    gchar             series[16];
    gint              len;
    GTypeQuery        base;

    g_type_query (MM_TYPE_BROADBAND_MODEM, &base);
    if (base.class_size != sizeof (MMBroadbandModemClass) ||
        base.instance_size != sizeof (MMBroadbandModem))
        return FALSE;

    /* a text that begins with "1.24." */
    len = g_snprintf (series, sizeof (series), "%c%d.%d.", 0, MM_MAJOR_VERSION, MM_MINOR_VERSION);
    return g_file_get_contents ("/proc/self/exe", &program, &size, NULL) &&
           memmem (program, size, series, len);
}

MM_PLUGIN_NAMED_CREATOR_SCOPE MMPlugin *
mm_plugin_create_mt6771 (void)
{
    static const gchar *subsystems[] = { "wwan", "net", NULL };
    static const gchar *drivers[] = { "md1-mt6771", NULL };

    if (!fits ()) {
        g_warning ("mt6771: built for another ModemManager than this one, so flight mode is not available");
        return NULL;
    }

    return MM_PLUGIN (g_object_new (MM_TYPE_PLUGIN_MT6771,
                                    MM_PLUGIN_NAME,               MM_MODULE_NAME,
                                    MM_PLUGIN_ALLOWED_SUBSYSTEMS, subsystems,
                                    MM_PLUGIN_ALLOWED_DRIVERS,    drivers,
                                    MM_PLUGIN_ALLOWED_AT,         TRUE,
                                    NULL));
}

static void
mm_plugin_mt6771_init (MMPluginMt6771 *self)
{
}

static void
mm_plugin_mt6771_class_init (MMPluginMt6771Class *klass)
{
    MM_PLUGIN_CLASS (klass)->create_modem = create_modem;
}
