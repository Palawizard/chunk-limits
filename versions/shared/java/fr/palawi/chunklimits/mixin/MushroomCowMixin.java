package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.world.entity.animal.MushroomCow;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/** A sheared mooshroom becomes a cow without {@code convertTo}: the mooshroom is removed first. */
@Mixin(MushroomCow.class)
abstract class MushroomCowMixin {
    @Inject(method = "shear", at = @At("HEAD"))
    private void chunklimits$enterShear(CallbackInfo ci) {
        if (!((MushroomCow) (Object) this).level().isClientSide()) {
            EntityAdds.TRACKER.enterSpared();
        }
    }

    @Inject(method = "shear", at = @At("RETURN"))
    private void chunklimits$exitShear(CallbackInfo ci) {
        if (!((MushroomCow) (Object) this).level().isClientSide()) {
            EntityAdds.TRACKER.exitSpared();
        }
    }
}
