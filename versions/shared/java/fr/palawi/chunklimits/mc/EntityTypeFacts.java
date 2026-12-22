package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.core.rules.TargetFacts;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.core.registries.Registries;
import net.minecraft.tags.TagKey;
import net.minecraft.world.entity.EntityType;

/** What the game knows about an entity type, for entity rules (RULE-01). */
final class EntityTypeFacts implements TargetFacts<EntityType<?>> {
    static final EntityTypeFacts INSTANCE = new EntityTypeFacts();

    private EntityTypeFacts() {}

    @Override
    public String id(EntityType<?> type) {
        return BuiltInRegistries.ENTITY_TYPE.getKey(type).toString();
    }

    @Override
    public boolean hasTag(EntityType<?> type, String tag) {
        return type.builtInRegistryHolder().is(TagKey.create(Registries.ENTITY_TYPE, Ids.of(tag)));
    }

    @Override
    public boolean inGroup(EntityType<?> type, String group) {
        return type.getCategory().getName().equals(group);
    }

    @Override
    public boolean knownId(String id) {
        return BuiltInRegistries.ENTITY_TYPE.containsKey(Ids.of(id));
    }

    @Override
    public boolean knownTag(String tag) {
        return Ids.knownTag(BuiltInRegistries.ENTITY_TYPE, TagKey.create(Registries.ENTITY_TYPE, Ids.of(tag)));
    }
}
