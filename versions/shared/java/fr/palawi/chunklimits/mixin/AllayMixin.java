package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.world.entity.animal.allay.Allay;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/** A duplicated allay: the amethyst shard is used up. */
@Mixin(Allay.class)
abstract class AllayMixin {
    @Inject(method = "duplicateAllay", at = @At("HEAD"))
    private void chunklimits$enterDuplication(CallbackInfo ci) {
        if (!((Allay) (Object) this).level().isClientSide()) {
            EntityAdds.TRACKER.enterSpared();
        }
    }

    @Inject(method = "duplicateAllay", at = @At("RETURN"))
    private void chunklimits$exitDuplication(CallbackInfo ci) {
        if (!((Allay) (Object) this).level().isClientSide()) {
            EntityAdds.TRACKER.exitSpared();
        }
    }
}
