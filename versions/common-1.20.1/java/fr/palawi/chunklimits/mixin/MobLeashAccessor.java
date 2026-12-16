package fr.palawi.chunklimits.mixin;

import net.minecraft.nbt.CompoundTag;
import net.minecraft.world.entity.Mob;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.gen.Accessor;

@Mixin(Mob.class)
public interface MobLeashAccessor {
    /** The lead holder saved on disk, until the mob finds it again; null otherwise. */
    @Accessor("leashInfoTag")
    CompoundTag chunklimits$leashInfoTag();
}
