package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import java.util.List;
import net.minecraft.sounds.SoundSource;
import net.minecraft.world.entity.animal.MushroomCow;
import net.minecraft.world.item.ItemStack;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * A sheared mooshroom becomes a cow without {@code convertTo}: the mooshroom is removed first. Forge
 * moves the body of {@code shear} to {@code shearInternal}, which shears and dispensers reach
 * without {@code shear}; the method is Forge's own, so it has no mapping.
 */
@Mixin(MushroomCow.class)
abstract class MushroomCowMixin {
    @Inject(method = "shearInternal", at = @At("HEAD"), remap = false)
    private void chunklimits$enterShear(SoundSource source, CallbackInfoReturnable<List<ItemStack>> cir) {
        EntityAdds.TRACKER.enterSpared();
    }

    @Inject(method = "shearInternal", at = @At("RETURN"), remap = false)
    private void chunklimits$exitShear(SoundSource source, CallbackInfoReturnable<List<ItemStack>> cir) {
        EntityAdds.TRACKER.exitSpared();
    }
}
