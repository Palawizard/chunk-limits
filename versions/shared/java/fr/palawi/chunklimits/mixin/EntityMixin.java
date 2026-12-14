package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.CountedEntity;
import fr.palawi.chunklimits.mc.EntityCount;
import net.minecraft.world.entity.Entity;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Unique;

/** Keeps on each entity what it was counted for (see {@link CountedEntity}). */
@Mixin(Entity.class)
abstract class EntityMixin implements CountedEntity {
    @Unique
    private EntityCount chunklimits$count;

    @Override
    public EntityCount chunklimits$count() {
        return chunklimits$count;
    }

    @Override
    public void chunklimits$count(EntityCount count) {
        chunklimits$count = count;
    }
}
