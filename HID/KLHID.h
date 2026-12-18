// Accès aux claviers par les API publiques d'IOKit (aucune extension système, aucun droit administrateur).
// En C : les types IOHIDEventSystemClient / IOHIDServiceClient sont plus sûrs à manier ici qu'en Swift.

#ifndef KLHID_H
#define KLHID_H

#include <CoreFoundation/CoreFoundation.h>
#include <stdbool.h>
#include <stdint.h>

CF_IMPLICIT_BRIDGING_ENABLED
CF_ASSUME_NONNULL_BEGIN

/// Claviers connectés : tableau de dictionnaires. Clés : "id" (registre IOKit), "vendor", "product",
/// "name", "transport", "driver", "builtIn", "fnMap" (macOS a-t-il une table Fn pour ce clavier ?).
CFArrayRef KLCopyKeyboards(void) CF_RETURNS_RETAINED;

enum {
    KLMappingFailed = 0,      // macOS a refusé
    KLMappingVerified = 1,    // posé et relu
    KLMappingUnverified = 2,  // posé, mais macOS ne le laisse pas relire
};

/// Pose la table de touches d'un clavier. `pairs` = source, destination, source, destination…
/// `managed` = toutes les sources que KeyLink peut poser : les réglages hidutil faits par d'autres sur
/// d'autres touches sont conservés. count = 0 retire la table de KeyLink.
int KLSetMapping(uint64_t serviceID, const uint64_t *_Nullable pairs, int count,
                 const uint64_t *managed, int managedCount);

/// Appelle `callback` (fil principal) à chaque branchement ou débranchement d'un périphérique HID.
typedef void (*KLChangeCallback)(void);
void KLWatchDevices(KLChangeCallback callback);

/// Autorisation « Surveillance de l'entrée » : 0 accordée, 1 refusée, 2 jamais demandée.
int KLInputAccess(void);
void KLRequestInputAccess(void);

/// Suit la touche Fn/Globe, et elle seule, sur les claviers donnés (fabricant, modèle, fabricant, modèle…).
/// Retourne 0 si tout va bien, sinon le code d'erreur d'IOKit.
typedef void (*KLFnCallback)(bool down);
int KLFnStart(const uint32_t *vendorsAndProducts, int deviceCount, KLFnCallback callback);
void KLFnStop(void);

CF_ASSUME_NONNULL_END
CF_IMPLICIT_BRIDGING_DISABLED

#endif
