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
 * moves the body of {@code shear}, which a dispenser calls, to {@code shearInternal}, which a
 * player's shears reach through {@code onSheared}; the method is Forge's own, so it has no mapping.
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
