package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.core.ModInfo;
import java.nio.file.Path;

/** State shared by the loader entry points and the mixins of every band. */
public final class ChunkLimitsMod {
    private static volatile String version = "unknown";
    private static volatile Path configDir;
    private static volatile PermissionCheck permissions = PermissionCheck.OP_LEVELS;

    private ChunkLimitsMod() {}

    public static void init(String modVersion, Path loaderConfigDir, PermissionCheck loaderPermissions) {
        if (modVersion == null || modVersion.isBlank()) {
            throw new IllegalArgumentException("The loader gave no version for " + ModInfo.MOD_ID + ".");
        }
        version = modVersion;
        configDir = loaderConfigDir;
        permissions = loaderPermissions;
    }

    public static PermissionCheck permissions() {
        return permissions;
    }

    /** The loader's config folder. */
    public static Path configDir() {
        return configDir;
    }

    public static String version() {
        return version;
    }
}
