package fr.palawi.chunklimits.testmod.fabric.mixin;

import fr.palawi.chunklimits.testmod.CqTestCommands;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.level.entity.EntityAccess;
import net.minecraft.world.level.entity.PersistentEntitySectionManager;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/** Where Forge and NeoForge fire their event for an entity that joins a level. */
@Mixin(PersistentEntitySectionManager.class)
abstract class EntityJoinTestMixin {
    @Inject(method = "addEntity(Lnet/minecraft/world/level/entity/EntityAccess;Z)Z", at = @At("HEAD"))
    private void cqtest$join(EntityAccess access, boolean loadedFromDisk, CallbackInfoReturnable<Boolean> cir) {
        if (access instanceof Entity entity) {
            CqTestCommands.onEntityJoin(entity);
        }
    }
}
