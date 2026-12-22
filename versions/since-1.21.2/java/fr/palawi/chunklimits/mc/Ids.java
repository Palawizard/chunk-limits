package fr.palawi.chunklimits.mc;

import net.minecraft.core.Registry;
import net.minecraft.resources.ResourceLocation;
import net.minecraft.tags.TagKey;
import net.minecraft.world.level.Level;

/** Ids and tags of the game; one copy per version that changes their calls. */
final class Ids {
    private Ids() {}

    /** A resource id already checked by the config ({@code namespace:path}). */
    static ResourceLocation of(String id) {
        return ResourceLocation.parse(id);
    }

    static String dimension(Level level) {
        return level.dimension().location().toString();
    }

    /**
     * Whether an element of the registry has the tag. A tag a datapack reload dropped stays in the
     * registry's tag map; the holders lose it.
     */
    static <T> boolean knownTag(Registry<T> registry, TagKey<T> tag) {
        return registry.listElements().anyMatch(holder -> holder.is(tag));
    }
}
