package fr.palawi.chunklimits.testmod;

import java.util.Set;
import net.minecraft.core.Registry;
import net.minecraft.resources.ResourceLocation;
import net.minecraft.world.entity.Entity;

/** Registry lookups and entity tags; one copy per version that changes them. */
final class CqLookup {
    private CqLookup() {}

    static <T> T byId(Registry<T> registry, ResourceLocation id) {
        return registry.getValue(id);
    }

    static Set<String> tags(Entity entity) {
        return entity.getTags();
    }
}
