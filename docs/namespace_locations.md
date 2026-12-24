# Namespaces and Where They Live

## Scripts

a lot of methods but here are the special cases

- playAnimation()

includes molang as well as animations and animation controllers

- runCommand()

includes the /playAnimation command and more mentioned in the Commands section

## Behavior and Resource Files

`namespace:*`

`geometry.namespace.*`
`animation.namespace.*`
`controller.animation.namespace.*`
`controller.render.namespace.*`

### special cases

-  dialogue includes rawtext which have localization namespaces

## Molang

queries

`q.property(namespace:*)`
`q.hasproperty(namespace:*)`

## Commands

`animation.namespace.*`
`controller.animation.namespace*`

from /playnanimation

block and entity types from

/setblock
/fill
/spawnentity

`@e[type=namespace:*]`

## Rawtext

localization

`item.namespace:*`
`entity.namespace:*`
`namespace.*`
