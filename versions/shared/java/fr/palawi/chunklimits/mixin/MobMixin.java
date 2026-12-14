package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.world.entity.EntityType;
import net.minecraft.world.entity.Mob;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/** A mob converting into another: the game removes the old one even when the new one is refused. */
@Mixin(Mob.class)
abstract class MobMixin {
    @Inject(method = "convertTo", at = @At("HEAD"))
    private <T extends Mob> void chunklimits$enterConversion(
            EntityType<T> type, boolean keepEquipment, CallbackInfoReturnable<T> cir) {
        EntityAdds.TRACKER.enterSpared();
    }

    @Inject(method = "convertTo", at = @At("RETURN"))
    private <T extends Mob> void chunklimits$exitConversion(
            EntityType<T> type, boolean keepEquipment, CallbackInfoReturnable<T> cir) {
        EntityAdds.TRACKER.exitSpared();
    }
}
