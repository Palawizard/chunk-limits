package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.world.entity.ConversionParams;
import net.minecraft.world.entity.ConversionType;
import net.minecraft.world.entity.EntitySpawnReason;
import net.minecraft.world.entity.EntityType;
import net.minecraft.world.entity.Mob;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * A mob that converts into another is spared: the old one is removed anyway. Slimes split through the
 * same method, and theirs are new mobs like any other.
 */
@Mixin(Mob.class)
abstract class MobMixin {
    @Inject(
            method = "convertTo(Lnet/minecraft/world/entity/EntityType;Lnet/minecraft/world/entity/ConversionParams;"
                    + "Lnet/minecraft/world/entity/EntitySpawnReason;"
                    + "Lnet/minecraft/world/entity/ConversionParams$AfterConversion;)Lnet/minecraft/world/entity/Mob;",
            at = @At("HEAD"))
    private <T extends Mob> void chunklimits$enterConversion(
            EntityType<T> type,
            ConversionParams params,
            EntitySpawnReason reason,
            ConversionParams.AfterConversion<T> after,
            CallbackInfoReturnable<T> cir) {
        if (params.type() == ConversionType.SINGLE) {
            EntityAdds.TRACKER.enterSpared();
        }
    }

    @Inject(
            method = "convertTo(Lnet/minecraft/world/entity/EntityType;Lnet/minecraft/world/entity/ConversionParams;"
                    + "Lnet/minecraft/world/entity/EntitySpawnReason;"
                    + "Lnet/minecraft/world/entity/ConversionParams$AfterConversion;)Lnet/minecraft/world/entity/Mob;",
            at = @At("RETURN"))
    private <T extends Mob> void chunklimits$exitConversion(
            EntityType<T> type,
            ConversionParams params,
            EntitySpawnReason reason,
            ConversionParams.AfterConversion<T> after,
            CallbackInfoReturnable<T> cir) {
        if (params.type() == ConversionType.SINGLE) {
            EntityAdds.TRACKER.exitSpared();
        }
    }
}
